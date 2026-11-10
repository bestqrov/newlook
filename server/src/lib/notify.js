import { DateTime } from "luxon"
import { config } from "../config.js"
import { Booking, Business, Device, QueueEntry } from "../models.js"
import { sendPush } from "./push.js"

export const PUSH_LANGS = ["ar", "fr", "en", "es"]

/** Notification texts. {x} placeholders are filled by fill(). */
const TEXT = {
  newBooking: {
    ar: ["📅 حجز جديد", "{name} · {service} · {when}"],
    fr: ["📅 Nouvelle réservation", "{name} · {service} · {when}"],
    en: ["📅 New booking", "{name} · {service} · {when}"],
    es: ["📅 Nueva reserva", "{name} · {service} · {when}"],
  },
  newQueue: {
    ar: ["🪑 كليان جديد فالصف", "{name} · {n} فالصف دابا"],
    fr: ["🪑 Nouveau client dans la file", "{name} · {n} en attente"],
    en: ["🪑 New client in the queue", "{name} · {n} waiting"],
    es: ["🪑 Nuevo cliente en la cola", "{name} · {n} en espera"],
  },
  confirmed: {
    ar: ["✅ تأكد الحجز ديالك", "{biz} كيتسناك {when} · {service}"],
    fr: ["✅ Réservation confirmée", "{biz} vous attend le {when} · {service}"],
    en: ["✅ Booking confirmed", "{biz} expects you on {when} · {service}"],
    es: ["✅ Reserva confirmada", "{biz} te espera el {when} · {service}"],
  },
  cancelled: {
    ar: ["❌ تلغى الحجز ديالك", "{biz} لغى موعد {when}. تقدر تحجز وقت آخر من التطبيق."],
    fr: ["❌ Réservation annulée", "{biz} a annulé le rendez-vous du {when}. Réservez un autre créneau dans l’app."],
    en: ["❌ Booking cancelled", "{biz} cancelled your {when} appointment. Book another time in the app."],
    es: ["❌ Reserva cancelada", "{biz} canceló la cita del {when}. Reserva otra hora en la app."],
  },
  reminder: {
    ar: ["⏰ عندك موعد قريب", "{biz} على {time} · {service}"],
    fr: ["⏰ Rendez-vous bientôt", "{biz} à {time} · {service}"],
    en: ["⏰ Appointment soon", "{biz} at {time} · {service}"],
    es: ["⏰ Cita pronto", "{biz} a las {time} · {service}"],
  },
  queueNext: {
    ar: ["💈 نتا اللي من بعد!", "قرّب ل{biz}، دورك جاي دابا."],
    fr: ["💈 Vous êtes le prochain !", "Rapprochez-vous de {biz}, c’est bientôt votre tour."],
    en: ["💈 You're next!", "Head to {biz}, your turn is coming up."],
    es: ["💈 ¡Eres el siguiente!", "Acércate a {biz}, ya casi es tu turno."],
  },
}

const fill = (s, vars) => s.replace(/\{(\w+)\}/g, (_, k) => String(vars[k] ?? ""))
export function render(kind, lang, vars) {
  const t = TEXT[kind][PUSH_LANGS.includes(lang) ? lang : "ar"]
  return { title: fill(t[0], vars), body: fill(t[1], vars) }
}

const local = (d) => DateTime.fromJSDate(d).setZone(config.timezone)
const when = (d) => local(d).toFormat("dd/MM HH:mm")
const time = (d) => local(d).toFormat("HH:mm")
const dayOf = (d) => local(d).toISODate()

async function toOwner(businessId, kind, vars, data) {
  const b = await Business.findById(businessId).select("userId").lean()
  if (!b?.userId) return
  const devices = await Device.find({ userId: b.userId }).lean()
  await Promise.all(devices.map((d) => sendPush(d.token, { ...render(kind, d.lang, vars), data })))
}

/** Pro: a client booked. */
export async function notifyNewBooking(booking) {
  await toOwner(booking.businessId, "newBooking",
    { name: booking.clientName, service: booking.serviceName, when: when(booking.startsAt) },
    { type: "booking", bookingId: String(booking._id), day: dayOf(booking.startsAt) })
}

/** Pro: someone joined the walk-in queue. */
export async function notifyNewQueueEntry(entry) {
  const n = await QueueEntry.countDocuments({ businessId: entry.businessId, status: "waiting" })
  await toOwner(entry.businessId, "newQueue", { name: entry.name, n }, { type: "queue" })
}

/** Client: the pro confirmed or cancelled their booking. */
export async function notifyBookingStatus(bookingId, status) {
  if (status !== "confirmed" && status !== "cancelled") return
  const x = await Booking.findById(bookingId).select("+clientPushToken").lean()
  if (!x?.clientPushToken) return
  const b = await Business.findById(x.businessId).select("name").lean()
  await sendPush(x.clientPushToken, {
    ...render(status, x.clientLang, { biz: b?.name ?? "", when: when(x.startsAt), service: x.serviceName }),
    data: { type: "client_booking", businessId: String(x.businessId), status },
  })
}

/** Client: first in line after the pro served / skipped someone. Sent once per entry. */
export async function notifyQueueNext(businessId) {
  const first = await QueueEntry.findOne({ businessId, status: "waiting" }).sort({ createdAt: 1 }).select("+pushToken").lean()
  if (!first?.pushToken || first.nextNotifiedAt) return
  const claimed = await QueueEntry.updateOne({ _id: first._id, nextNotifiedAt: null }, { $set: { nextNotifiedAt: new Date() } })
  if (!claimed.modifiedCount) return
  const b = await Business.findById(businessId).select("name").lean()
  await sendPush(first.pushToken, { ...render("queueNext", first.lang, { biz: b?.name ?? "" }), data: { type: "queue_turn", entryId: String(first._id) } })
}

/**
 * Client: reminder about 1 h before the appointment (bookings made at least 30 min earlier).
 * Each booking is claimed atomically, so several server instances never double-send.
 */
export async function sendDueReminders(now = new Date()) {
  const due = await Booking.find({
    status: { $in: ["pending", "confirmed"] },
    reminderSentAt: null,
    startsAt: { $gt: new Date(now.getTime() + 10 * 60_000), $lte: new Date(now.getTime() + 65 * 60_000) },
    createdAt: { $lte: new Date(now.getTime() - 30 * 60_000) },
    clientPushToken: { $exists: true, $ne: "" },
  }).select("+clientPushToken").limit(200).lean()
  let sent = 0
  for (const x of due) {
    const claimed = await Booking.updateOne({ _id: x._id, reminderSentAt: null }, { $set: { reminderSentAt: now } })
    if (!claimed.modifiedCount) continue
    const b = await Business.findById(x.businessId).select("name").lean()
    await sendPush(x.clientPushToken, {
      ...render("reminder", x.clientLang, { biz: b?.name ?? "", time: time(x.startsAt), service: x.serviceName }),
      data: { type: "client_booking", businessId: String(x.businessId), status: "reminder" },
    })
    sent++
  }
  return sent
}

/** Fire-and-forget wrapper for request handlers. */
export const later = (p) => { p.catch((e) => console.error("[notify]", e.message)) }
