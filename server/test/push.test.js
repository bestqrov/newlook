import { test, before, after, beforeEach } from "node:test"
import assert from "node:assert/strict"
import { startServer, stopServer, client, createPro, tomorrow } from "./helpers.js"

let sent = []
let push, notify, models

before(async () => {
  await startServer()
  push = await import("../src/lib/push.js")
  notify = await import("../src/lib/notify.js")
  models = await import("../src/models.js")
  push.setPushTransport(async (token, msg) => { sent.push({ token, ...msg }); return token.startsWith("dead") ? "invalid" : "ok" })
})
after(async () => { push.setPushTransport(null); await stopServer() })
beforeEach(() => { sent = [] })

const TOKEN = (s) => `${s}-${"x".repeat(30)}`
/** Notifications are fire-and-forget: wait until they arrive. */
async function waitFor(n) {
  for (let i = 0; i < 50 && sent.length < n; i++) await new Promise((r) => setTimeout(r, 20))
  return sent
}

async function book(businessId, serviceId, extra = {}) {
  const slots = (await client()(`/api/businesses/${businessId}/slots?service=${serviceId}&day=${tomorrow()}`)).data.slots
  return client()(`/api/businesses/${businessId}/bookings`, { body: { serviceId, startsAt: slots[0], name: "Sara", phone: "0611112222", ...extra } })
}

test("pro devices: register, new booking notifies in the pro's language, logout removes", async () => {
  const { c, businessId, services } = await createPro("حلاقة رجالية")
  assert.equal((await c("/api/me/devices", { body: { token: TOKEN("pro"), lang: "fr" } })).status, 200)
  assert.equal((await c("/api/me/devices", { body: { token: "short" } })).status, 400)
  assert.equal((await client()("/api/me/devices", { body: { token: TOKEN("anon") } })).status, 401)

  const r = await book(businessId, services[0].id)
  assert.equal(r.status, 201, JSON.stringify(r.data))
  const [m] = await waitFor(1)
  assert.equal(m.token, TOKEN("pro"))
  assert.equal(m.title, "📅 Nouvelle réservation")
  assert.match(m.body, /^Sara · خدمة · \d\d\/\d\d \d\d:\d\d$/)
  assert.equal(m.data.type, "booking")
  assert.equal(m.data.day, tomorrow())

  await c("/api/me/devices", { method: "DELETE", body: { token: TOKEN("pro") } })
  assert.equal(await models.Device.countDocuments({ token: TOKEN("pro") }), 0)
})

test("client gets confirmed / cancelled in their language; token never leaks to the pro", async () => {
  const { c, businessId, services } = await createPro("حلاقة رجالية")
  const r = await book(businessId, services[0].id, { pushToken: TOKEN("client"), lang: "en" })
  const list = await c("/api/me/bookings")
  assert.ok(!JSON.stringify(list.data).includes(TOKEN("client")))
  await c(`/api/me/bookings/${r.data.id}`, { method: "PATCH", body: { status: "confirmed" } })
  const [m] = await waitFor(1)
  assert.equal(m.token, TOKEN("client"))
  assert.equal(m.title, "✅ Booking confirmed")
  sent = []
  await c(`/api/me/bookings/${r.data.id}`, { method: "PATCH", body: { status: "cancelled" } })
  assert.equal((await waitFor(1))[0].title, "❌ Booking cancelled")
})

test("queue: pro is told about new clients; the next client is told once", async () => {
  const { c, businessId } = await createPro("حلاقة رجالية")
  await c("/api/me/devices", { body: { token: TOKEN("barber") } })
  await c("/api/me/live", { method: "PATCH", body: { state: "free" } })
  const join = (name, phone, extra) => client()(`/api/businesses/${businessId}/queue`, { body: { name, phone, ...extra } })
  const a = await join("Ali", "0677777771")
  await join("Omar", "0677777772", { pushToken: TOKEN("omar"), lang: "ar" })
  const msgs = await waitFor(2)
  assert.deepEqual(msgs.map((m) => m.title), ["🪑 كليان جديد فالصف", "🪑 كليان جديد فالصف"])
  assert.match(msgs[1].body, /Omar · 2/)
  sent = []
  await c(`/api/me/queue/${a.data.id}/serve`, { method: "POST" })
  const [next] = await waitFor(1)
  assert.equal(next.token, TOKEN("omar"))
  assert.equal(next.title, "💈 نتا اللي من بعد!")
  sent = []
  await join("Sami", "0677777773")
  await waitFor(1)
  assert.ok(!sent.some((m) => m.token === TOKEN("omar")), "notified only once")
})

test("reminders: ~1 h before, once, only for app bookings made earlier", async () => {
  const { businessId } = await createPro("حلاقة رجالية")
  const now = new Date()
  const base = { businessId, serviceName: "Fade", price: 50, clientName: "A", clientPhone: "+212611111111", status: "confirmed" }
  const at = (min) => new Date(now.getTime() + min * 60_000)
  const created = at(-120)
  const docs = await models.Booking.insertMany([
    { ...base, startsAt: at(60), endsAt: at(90), clientPushToken: TOKEN("due"), clientLang: "es" },
    { ...base, startsAt: at(180), endsAt: at(210), clientPushToken: TOKEN("later") },
    { ...base, startsAt: at(60), endsAt: at(90) },
    { ...base, startsAt: at(60), endsAt: at(90), clientPushToken: TOKEN("cancelled"), status: "cancelled" },
  ])
  await models.Booking.collection.updateMany({ _id: { $in: docs.map((d) => d._id) } }, { $set: { createdAt: created } })
  assert.equal(await notify.sendDueReminders(now), 1)
  assert.equal(sent[0].token, TOKEN("due"))
  assert.equal(sent[0].title, "⏰ Cita pronto")
  assert.equal(await notify.sendDueReminders(now), 0)
})

test("dead tokens are forgotten; send failures never break the request", async () => {
  const { c, businessId, services } = await createPro("حلاقة رجالية")
  await c("/api/me/devices", { body: { token: TOKEN("dead") } })
  push.setPushTransport(async (token) => { sent.push({ token }); if (token.startsWith("dead")) return "invalid"; throw new Error("network") })
  const r = await book(businessId, services[0].id)
  assert.equal(r.status, 201)
  await waitFor(1)
  for (let i = 0; i < 20 && (await models.Device.countDocuments({ token: TOKEN("dead") })); i++) await new Promise((res) => setTimeout(res, 20))
  assert.equal(await models.Device.countDocuments({ token: TOKEN("dead") }), 0)
  push.setPushTransport(async (token, msg) => { sent.push({ token, ...msg }); return "ok" })
})

test("message texts exist in the 4 languages", () => {
  for (const lang of notify.PUSH_LANGS) {
    for (const kind of ["newBooking", "newQueue", "confirmed", "cancelled", "reminder", "queueNext"]) {
      const m = notify.render(kind, lang, { name: "N", service: "S", when: "W", biz: "B", time: "T", n: 1 })
      assert.ok(m.title && m.body && !m.body.includes("{"), `${kind}/${lang}`)
    }
  }
  assert.equal(notify.render("confirmed", "xx", { biz: "B" }).title, "✅ تأكد الحجز ديالك")
})
