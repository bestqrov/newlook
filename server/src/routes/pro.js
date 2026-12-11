import { Router } from "express"
import { z } from "zod"
import { DateTime } from "luxon"
import { limiter } from "../lib/limits.js"
import { config } from "../config.js"
import { Booking, Business, Device, Offer, Payment, Plan, Portfolio, Service, Subscription } from "../models.js"
import {
  CATEGORIES, CITIES, COUNTRY_CODES, HttpError, cityInCountry, countryFilter, ah, badRequest, businessIsActive, conflict, normalizePhone,
  notFound, parse, requireId,
} from "../lib/common.js"
import { requireAuth } from "../lib/auth.js"
import { PRIVATE_DIR, PUBLIC_DIR, removeUpload, saveUpload, upload } from "../lib/uploads.js"
import { categoryByKey, categoryByValue } from "../catalog/categories.js"
import { addressSchema, checkHammamExtras, parseAmenities, parseExtras, parseTags } from "../lib/extras.js"
import { presentMany } from "../lib/present.js"
import { PUSH_LANGS, later, notifyBookingStatus } from "../lib/notify.js"

const r = Router()
r.use(requireAuth)

const uploadLimiter = limiter(60 * 60_000, 30)

async function myBusiness(req, { required = true } = {}) {
  const b = await Business.findOne({ userId: req.user._id })
  if (!b && required) throw notFound("no_business")
  return b
}

const svcOut = (s) => ({ id: String(s._id), name: s.name, price: s.price, durationMinutes: s.durationMinutes })
const workOut = (w) => ({ id: String(w._id), title: w.title, caption: w.caption, imageUrl: w.imageUrl, tags: w.tags ?? [] })

// ─── Business profile ───────────────────────────────────────────────
r.get("/business", ah(async (req, res) => {
  const b = await myBusiness(req, { required: false })
  if (!b) return res.json({ business: null })
  const [services, works, sub] = await Promise.all([
    Service.find({ businessId: b._id }).sort({ createdAt: -1 }).lean(),
    Portfolio.find({ businessId: b._id }).sort({ createdAt: -1 }).lean(),
    Subscription.findOne({ businessId: b._id }).populate("planId", "name").lean(),
  ])
  const [presented] = await presentMany([b.toObject()])
  res.json({
    business: { ...b.toJSON(), categoryKey: presented.categoryKey, live: presented.live, todayStatus: presented.todayStatus, currentAudience: presented.currentAudience },
    services: services.map(svcOut),
    works: works.map(workOut),
    subscription: sub && { status: sub.status, expiresAt: sub.expiresAt, planName: sub.planId?.name ?? null },
  })
}))

const bizInput = z.object({
  name: z.string().trim().min(2).max(100),
  category: z.enum(CATEGORIES),
  city: z.enum(CITIES),
  country: z.enum(COUNTRY_CODES).default("MA"),
  bio: z.string().trim().max(1000).default(""),
  phone: z.string().trim().max(30).default(""),
  published: z.boolean().default(false),
  address: addressSchema.optional(),
  amenities: z.array(z.string()).optional(),
  extras: z.record(z.any()).optional(),
})

r.put("/business", ah(async (req, res) => {
  const { address, amenities: amenInput, extras: extrasInput, ...body } = parse(bizInput, req.body)
  let phone = ""
  if (!cityInCountry(body.city, body.country)) throw badRequest("invalid_city")
  if (body.phone) { phone = normalizePhone(body.phone, body.country); if (!phone) throw badRequest("invalid_phone") }
  const existing = await myBusiness(req, { required: false })
  const key = categoryByValue(body.category).key
  const sameCategory = existing?.category === body.category
  const extras = parseExtras(key, extrasInput ?? (sameCategory ? existing.extras : {}))
  const allowed = categoryByKey(key).amenities
  const amenities = amenInput !== undefined ? parseAmenities(key, amenInput) : (existing?.amenities ?? []).filter((a) => allowed.includes(a))
  if (key === "hammam") {
    const serviceIds = existing ? (await Service.find({ businessId: existing._id }).distinct("_id")).map(String) : []
    checkHammamExtras(extras, { hours: existing?.hours ?? [], serviceIds })
  }
  const b = await Business.findOneAndUpdate(
    { userId: req.user._id },
    { $set: { ...body, phone, extras, amenities, ...(address && { address }) } },
    { upsert: true, new: true, runValidators: true },
  )
  if (!existing && config.trialDays > 0) {
    await Subscription.updateOne(
      { businessId: b._id },
      { $setOnInsert: { userId: req.user._id, status: "trial", startsAt: new Date(), expiresAt: DateTime.now().plus({ days: config.trialDays }).toJSDate() } },
      { upsert: true },
    )
  }
  res.json({ business: b.toJSON() })
}))

// ─── Working hours (several ranges per day → lunch breaks) ─────────
const hhmm = z.string().regex(/^([01]\d|2[0-3]):[0-5]\d$/)
r.put("/hours", ah(async (req, res) => {
  const { hours } = parse(z.object({
    hours: z.array(z.object({ weekday: z.number().int().min(0).max(6), start: hhmm, end: hhmm })).max(28),
  }), req.body)
  for (const h of hours) if (h.end <= h.start) throw badRequest("invalid_hours")
  for (let d = 0; d < 7; d++) {
    const day = hours.filter((h) => h.weekday === d).sort((a, c) => a.start.localeCompare(c.start))
    for (let i = 1; i < day.length; i++) if (day[i].start < day[i - 1].end) throw badRequest("overlapping_hours")
  }
  const b = await myBusiness(req)
  if (categoryByValue(b.category).key === "hammam") {
    const serviceIds = (await Service.find({ businessId: b._id }).distinct("_id")).map(String)
    checkHammamExtras(parseExtras("hammam", b.extras), { hours, serviceIds })
  }
  b.hours = hours
  await b.save()
  res.json({ hours: b.hours })
}))

// ─── Services ───────────────────────────────────────────────────────
const svcInput = z.object({
  name: z.string().trim().min(2).max(100),
  price: z.number().min(0).max(100000),
  durationMinutes: z.number().int().min(5).max(600),
})

r.post("/services", ah(async (req, res) => {
  const b = await myBusiness(req)
  if ((await Service.countDocuments({ businessId: b._id })) >= 100) throw badRequest("too_many_services")
  const s = await Service.create({ ...parse(svcInput, req.body), businessId: b._id })
  res.status(201).json({ service: svcOut(s) })
}))

r.patch("/services/:id", ah(async (req, res) => {
  const b = await myBusiness(req)
  const s = await Service.findOneAndUpdate({ _id: requireId(req.params.id), businessId: b._id }, { $set: parse(svcInput.partial(), req.body) }, { new: true, runValidators: true })
  if (!s) throw notFound()
  res.json({ service: svcOut(s) })
}))

r.delete("/services/:id", ah(async (req, res) => {
  const b = await myBusiness(req)
  const out = await Service.deleteOne({ _id: requireId(req.params.id), businessId: b._id })
  if (!out.deletedCount) throw notFound()
  await Business.updateOne({ _id: b._id }, { $pull: { "extras.ritualSteps": req.params.id } })
  res.json({ ok: true })
}))

// ─── Live status (barber: free/busy/closed, hammam: quiet/moderate/crowded/closed) ──
const liveLimiter = limiter(60 * 60_000, 120)
r.patch("/live", liveLimiter, ah(async (req, res) => {
  const b = await myBusiness(req)
  const states = categoryByValue(b.category).liveStates
  if (!states.length) throw badRequest("feature_unavailable")
  const { state, waiting } = parse(z.object({ state: z.enum(states), waiting: z.number().int().min(0).max(50).optional() }), req.body)
  b.live = { state, waiting: waiting ?? 0, updatedAt: new Date() }
  await b.save()
  const [presented] = await presentMany([b.toObject()])
  res.json({ live: presented.live })
}))

// ─── Portfolio ──────────────────────────────────────────────────────
r.post("/portfolio", uploadLimiter, upload.single("image"), ah(async (req, res) => {
  const b = await myBusiness(req)
  const body = parse(z.object({ title: z.string().trim().min(1).max(100), caption: z.string().trim().max(300).default(""), tags: z.string().max(200).optional() }), req.body)
  const tags = parseTags(categoryByValue(b.category).key, body.tags)
  if ((await Portfolio.countDocuments({ businessId: b._id })) >= 200) throw badRequest("too_many_works")
  const rel = await saveUpload(req.file, { dir: PUBLIC_DIR, userId: req.user._id })
  const w = await Portfolio.create({ title: body.title, caption: body.caption, tags, businessId: b._id, filePath: rel, imageUrl: `/uploads/${rel}` })
  res.status(201).json({ work: workOut(w) })
}))

r.delete("/portfolio/:id", ah(async (req, res) => {
  const b = await myBusiness(req)
  const w = await Portfolio.findOneAndDelete({ _id: requireId(req.params.id), businessId: b._id })
  if (!w) throw notFound()
  await removeUpload(PUBLIC_DIR, w.filePath)
  res.json({ ok: true })
}))

r.patch("/portfolio/:id", ah(async (req, res) => {
  const b = await myBusiness(req)
  const { tags } = parse(z.object({ tags: z.array(z.string()).max(5) }), req.body)
  const w = await Portfolio.findOneAndUpdate({ _id: requireId(req.params.id), businessId: b._id }, { $set: { tags: parseTags(categoryByValue(b.category).key, tags) } }, { new: true })
  if (!w) throw notFound()
  res.json({ work: workOut(w) })
}))

// ─── Bookings ───────────────────────────────────────────────────────
r.get("/bookings", ah(async (req, res) => {
  const b = await myBusiness(req)
  const since = DateTime.now().minus({ days: 30 }).toJSDate()
  const list = await Booking.find({ businessId: b._id, startsAt: { $gte: since } }).sort({ startsAt: 1 }).limit(500).lean()
  res.json({
    bookings: list.map((x) => ({
      id: String(x._id), serviceName: x.serviceName, price: x.price, startsAt: x.startsAt, endsAt: x.endsAt,
      clientName: x.clientName, clientPhone: x.clientPhone, status: x.status, audience: x.audience ?? null,
      items: (x.items ?? []).map((i) => ({ name: i.name, price: i.price, durationMinutes: i.durationMinutes })),
      createdAt: x.createdAt,
    })),
  })
}))

const transitions = { pending: ["confirmed", "cancelled"], confirmed: ["done", "cancelled"], cancelled: [], done: [] }
r.patch("/bookings/:id", ah(async (req, res) => {
  const b = await myBusiness(req)
  const { status } = parse(z.object({ status: z.enum(["confirmed", "cancelled", "done"]) }), req.body)
  const allowedFrom = Object.keys(transitions).filter((k) => transitions[k].includes(status))
  const x = await Booking.findOneAndUpdate({ _id: requireId(req.params.id), businessId: b._id, status: { $in: allowedFrom } }, { $set: { status } }, { new: true })
  if (!x) throw conflict("invalid_transition")
  later(notifyBookingStatus(x._id, status))
  res.json({ status: x.status })
}))

// ─── Push notification devices (the pro's phones) ─────────────────
const deviceInput = z.object({ token: z.string().min(20).max(4096), lang: z.enum(PUSH_LANGS).default("ar") })
r.post("/devices", ah(async (req, res) => {
  const { token, lang } = parse(deviceInput, req.body)
  // A token belongs to one phone: re-registering moves it to the signed-in account.
  await Device.updateOne({ token }, { $set: { userId: req.user._id, lang } }, { upsert: true })
  if ((await Device.countDocuments({ userId: req.user._id })) > 10) {
    const old = await Device.find({ userId: req.user._id }).sort({ updatedAt: -1 }).skip(10).select("_id").lean()
    await Device.deleteMany({ _id: { $in: old.map((d) => d._id) } })
  }
  res.json({ ok: true })
}))

r.delete("/devices", ah(async (req, res) => {
  const { token } = parse(deviceInput.pick({ token: true }), req.body)
  await Device.deleteOne({ token, userId: req.user._id })
  res.json({ ok: true })
}))

// ─── Client offers in my city & specialty ──────────────────────────
r.get("/offers", ah(async (req, res) => {
  const b = await myBusiness(req)
  const list = await Offer.find({
    status: "open", city: b.city, category: b.category, ...countryFilter(b.country ?? "MA"),
    $or: [{ preferredDate: null }, { preferredDate: { $gt: new Date() } }],
  }).sort({ createdAt: -1 }).limit(100).lean()
  res.json({ offers: list.map((o) => ({ id: String(o._id), serviceName: o.serviceName, proposedPrice: o.proposedPrice, preferredDate: o.preferredDate })) })
}))

// Atomic: only one pro can accept an offer.
r.post("/offers/:id/accept", ah(async (req, res) => {
  const b = await myBusiness(req)
  if (!(await businessIsActive(b._id))) throw new HttpError(402, "subscription_inactive")
  const body = parse(z.object({ appointmentAt: z.string().datetime(), message: z.string().trim().max(300).optional() }), req.body)
  const at = new Date(body.appointmentAt)
  if (at <= new Date()) throw badRequest("past_date")
  const o = await Offer.findOneAndUpdate(
    { _id: requireId(req.params.id), status: "open", businessId: null, city: b.city, category: b.category, ...countryFilter(b.country ?? "MA") },
    { $set: { status: "accepted", businessId: b._id, appointmentAt: at, location: `${b.name}, ${b.city}`, proMessage: body.message || "مرحباً بك! ننتظرك في الموعد." } },
    { new: true },
  )
  if (!o) throw conflict("offer_taken")
  res.json({ ok: true })
}))

// ─── Subscription payments (bank transfer + receipt) ───────────────
r.get("/payments", ah(async (req, res) => {
  const b = await myBusiness(req)
  const list = await Payment.find({ businessId: b._id }).sort({ createdAt: -1 }).limit(50).lean()
  res.json({ payments: list.map((p) => ({ id: String(p._id), amount: p.amount, status: p.status === "processing" ? "pending" : p.status, createdAt: p.createdAt })) })
}))

r.post("/payments", uploadLimiter, upload.single("receipt"), ah(async (req, res) => {
  const b = await myBusiness(req)
  const { planId } = parse(z.object({ planId: z.string() }), req.body)
  const plan = await Plan.findOne({ _id: requireId(planId), active: true }).lean()
  if (!plan) throw badRequest("invalid_plan")
  if ((await Payment.countDocuments({ businessId: b._id, status: { $in: ["pending", "processing"] } })) >= 3) throw new HttpError(429, "too_many_pending")
  const rel = await saveUpload(req.file, { dir: PRIVATE_DIR, userId: req.user._id, allowPdf: true })
  // The amount is ALWAYS the plan price, never a value sent by the browser.
  const p = await Payment.create({ businessId: b._id, userId: req.user._id, planId: plan._id, amount: plan.price, receiptPath: rel })
  res.status(201).json({ payment: { id: String(p._id), amount: p.amount, status: p.status, createdAt: p.createdAt } })
}))

export default r
