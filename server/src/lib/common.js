import fs from "node:fs"
import { DateTime } from "luxon"
import { config } from "../config.js"
import { Audit, Business, Booking, Lock, Plan, Subscription, isObjectId } from "../models.js"
import { toMinutes } from "./schedule.js"
import { categoryByValue } from "../catalog/categories.js"

export const CATEGORIES = ["حلاقة رجالية", "صالون نسائي", "الشعر والتصفيف", "العناية بالبشرة", "الأظافر", "الحمام والسبا", "المكياج"]
// Countries and their cities (same file as the website: src/lib/countries.json).
export const COUNTRIES = JSON.parse(fs.readFileSync(new URL("./countries.json", import.meta.url), "utf8"))
export const COUNTRY_CODES = COUNTRIES.map((c) => c.code)
export const countryOf = (code) => COUNTRIES.find((c) => c.code === (code || "MA")) ?? COUNTRIES[0]
export const CITIES = [...new Set(COUNTRIES.flatMap((c) => c.cities))]
export const cityInCountry = (city, code) => countryOf(code).cities.includes(city)
/** Mongo filter for a country; businesses created before countries existed are Moroccan. */
export const countryFilter = (code) => (code === "MA" ? { country: { $in: ["MA", null] } } : { country: code })

// ─── Errors ─────────────────────────────────────────────────────────
export class HttpError extends Error {
  constructor(status, code, message) { super(message || code); this.status = status; this.code = code }
}
export const badRequest = (code) => new HttpError(400, code)
export const notFound = (code = "not_found") => new HttpError(404, code)
export const forbidden = (code = "forbidden") => new HttpError(403, code)
export const conflict = (code) => new HttpError(409, code)

// Wrap async route handlers so rejections reach the error middleware.
export const ah = (fn) => (req, res, next) => Promise.resolve(fn(req, res, next)).catch(next)

export function parse(schema, data) {
  const r = schema.safeParse(data)
  if (!r.success) throw new HttpError(400, "invalid_input", r.error.issues.map((i) => `${i.path.join(".")}: ${i.message}`).join("; "))
  return r.data
}

export function requireId(v) {
  if (!isObjectId(v)) throw notFound()
  return v
}

// ─── Text search ────────────────────────────────────────────────────
/** Loose Arabic/Latin matching: ignores case, diacritics, hamza forms, ة/ه, ى/ي and the "ال" article. */
export function normalizeText(s) {
  return String(s || "").toLowerCase()
    .normalize("NFD").replace(/[̀-ًͯ-ٰٟـ]/g, "")
    .replace(/[أإآٱ]/g, "ا").replace(/ة/g, "ه").replace(/ى/g, "ي").replace(/ؤ/g, "و").replace(/ئ/g, "ي")
    .replace(/(^|\s)ال/g, "$1")
    .replace(/\s+/g, " ").trim()
}

/** Words that mean the same service: Darija, Modern Standard Arabic and French spellings. */
const SYNONYM_GROUPS = [
  ["مساج", "ماساج", "massage"],
  ["مكياج", "ماكياج", "maquillage", "makeup"],
  ["عروس", "عروسة", "mariée"],
  ["صبغة", "صباغة", "coloration", "couleur"],
  ["ليساج", "تمليس", "فرد", "lissage"],
  ["شلاغم", "شارب", "moustache"],
  ["طيحان", "تساقط", "chute"],
  ["سوان", "عناية", "تنظيف", "soin"],
  ["وجه", "بشرة", "visage"],
  ["كيس", "كاسة", "تقشير", "كوماج", "gommage", "kessa"],
  ["حلاوة", "شمع", "إزالة", "cire", "épilation"],
  ["بلدي", "مغربي", "beldi", "marocain"],
  ["زيت", "زيوت", "بالزيت", "بالزيوت", "huile", "huiles"],
  ["سخونة", "ساخنة", "chaude"],
  ["فوطة", "serviette"],
  ["سيشوار", "براشينغ", "brushing"],
  ["ديتوكس", "detox"],
  ["صابون", "savon"],
  ["غاسول", "ghassoul"],
  ["راس", "رأس", "crâne"],
].map((g) => g.map(normalizeText))
const SYNONYMS = new Map(SYNONYM_GROUPS.flatMap((g) => g.map((w) => [w, g])))

/** True when every word of `query` (or one of its synonyms) appears in `text` (after normalisation). */
export function textMatches(text, query) {
  const words = normalizeText(query).split(" ").filter(Boolean)
  const hay = normalizeText(text)
  return words.every((w) => (SYNONYMS.get(w) ?? [w]).some((alt) => hay.includes(alt)))
}

// ─── Phones ─────────────────────────────────────────────────────────
/**
 * Moroccan numbers stay "0XXXXXXXXX" (as before). Other numbers become "+<country code><number>".
 * A local number (no + or 00) is read in the given country. Returns null when invalid.
 */
export function normalizePhone(raw, country = "MA") {
  let p = String(raw || "").replace(/[^\d+]/g, "").replace(/^00/, "+")
  const ma = (x) => { if (/^[5-7]\d{8}$/.test(x)) x = "0" + x; return /^0[5-7]\d{8}$/.test(x) ? x : null }
  if (p.startsWith("+212")) return ma("0" + p.slice(4))
  if (p.startsWith("+")) return /^\+[1-9]\d{7,14}$/.test(p) ? p : null
  const c = countryOf(country)
  if (c.code === "MA") return ma(p)
  const local = p.replace(/^0+/, "")
  return /^\d{6,12}$/.test(local) ? `+${c.dial}${local}` : null
}

// ─── Subscriptions ──────────────────────────────────────────────────
export const subIsOk = (s) => !!s && ["active", "trial"].includes(s.status) && (!s.expiresAt || s.expiresAt > new Date())

/** Set of business ids (strings) whose subscription is currently valid. */
export async function activeBusinessIds(ids) {
  if (!ids.length) return new Set()
  const subs = await Subscription.find({ businessId: { $in: ids } }).lean()
  return new Set(subs.filter(subIsOk).map((s) => String(s.businessId)))
}

export async function businessIsActive(businessId) {
  const s = await Subscription.findOne({ businessId }).lean()
  return subIsOk(s)
}

/**
 * Extend (or start) a subscription with a plan. When still valid, the new
 * period is added to the current expiry, so early renewals keep their days.
 */
export async function extendSubscription(businessId, planId) {
  const [plan, biz, cur] = await Promise.all([
    Plan.findById(planId).lean(),
    Business.findById(businessId).lean(),
    Subscription.findOne({ businessId }).lean(),
  ])
  if (!plan) throw badRequest("invalid_plan")
  if (!biz) throw badRequest("invalid_business")
  const now = new Date()
  const stillValid = subIsOk(cur) && cur.expiresAt && cur.expiresAt > now
  const base = stillValid ? DateTime.fromJSDate(cur.expiresAt) : DateTime.fromJSDate(now)
  const expiresAt = base.plus({ months: plan.months }).toJSDate()
  const startsAt = stillValid && cur.status === "active" ? cur.startsAt : now
  return Subscription.findOneAndUpdate(
    { businessId },
    { $set: { userId: biz.userId, planId: plan._id, status: "active", startsAt, expiresAt } },
    { upsert: true, new: true },
  )
}

// ─── Locks (serialise bookings per business) ────────────────────────
export async function withLock(key, fn, { ttlMs = 10_000, tries = 40 } = {}) {
  for (let i = 0; i < tries; i++) {
    try {
      await Lock.create({ _id: key, expiresAt: new Date(Date.now() + ttlMs) })
      try { return await fn() } finally { await Lock.deleteOne({ _id: key }).catch(() => {}) }
    } catch (e) {
      if (e?.code !== 11000) throw e
      await Lock.deleteOne({ _id: key, expiresAt: { $lt: new Date() } }) // stale lock
      await new Promise((r) => setTimeout(r, 75))
    }
  }
  throw new HttpError(503, "busy")
}

// ─── Slots ──────────────────────────────────────────────────────────
const SLOT_STEP = 15
const MIN_NOTICE_MIN = 30

/**
 * Free start times (ISO strings) for `durationMinutes` on a given day (YYYY-MM-DD, Casablanca).
 * Hammams with a gender schedule need `audience` ("women" | "men").
 */
export async function computeSlots(business, durationMinutes, day, { audience } = {}) {
  const dayStart = DateTime.fromISO(day, { zone: config.timezone }).startOf("day")
  if (!dayStart.isValid) throw badRequest("invalid_day")
  const schedule = business.extras?.genderSchedule ?? []
  const usesAudience = categoryByValue(business.category).features.includes("gender_schedule") && schedule.length > 0
  if (usesAudience && !["women", "men"].includes(audience)) throw badRequest("audience_required")
  const dayEnd = dayStart.plus({ days: 1 })
  const busy = await Booking.find({
    businessId: business._id, status: { $in: ["pending", "confirmed"] },
    startsAt: { $lt: dayEnd.toJSDate() }, endsAt: { $gt: dayStart.toJSDate() },
  }).select("startsAt endsAt").lean()
  return freeSlots(business, durationMinutes, dayStart, busy, usesAudience ? audience : null)
}

/** Free start times (UTC ISO) of one day. `audience` null = ignore the women/men schedule. */
function freeSlots(business, durationMinutes, dayStart, busy, audience) {
  const weekday = dayStart.weekday % 7 // luxon: Mon=1..Sun=7 → Sun=0
  const ranges = (business.hours || []).filter((h) => h.weekday === weekday)
  if (!ranges.length) return []
  const schedule = business.extras?.genderSchedule ?? []
  const allowed = audience ? schedule.filter((s) => s.weekday === weekday && (s.audience === audience || s.audience === "mixed")) : null
  const earliest = Date.now() + MIN_NOTICE_MIN * 60_000
  const out = []
  for (const r of ranges) {
    const open = toMinutes(r.start), close = toMinutes(r.end)
    for (let m = open; m + durationMinutes <= close; m += SLOT_STEP) {
      if (allowed && !allowed.some((a) => toMinutes(a.start) <= m && m + durationMinutes <= toMinutes(a.end))) continue
      const s = dayStart.plus({ minutes: m }), e = s.plus({ minutes: durationMinutes })
      if (s.toMillis() < earliest) continue
      const clash = busy.some((b) => b.startsAt.getTime() < e.toMillis() && b.endsAt.getTime() > s.toMillis())
      if (!clash) out.push(s.toUTC().toISO())
    }
  }
  return [...new Set(out)].sort()
}

/**
 * Bookable start times left today for many businesses, in one bookings query.
 * `items` = [{ business, durationMinutes }] → Map(businessId → count). Women/men schedules count every audience.
 */
export async function slotsLeftToday(items) {
  const dayStart = DateTime.now().setZone(config.timezone).startOf("day")
  const dayEnd = dayStart.plus({ days: 1 })
  const busy = await Booking.find({
    businessId: { $in: items.map((i) => i.business._id) }, status: { $in: ["pending", "confirmed"] },
    startsAt: { $lt: dayEnd.toJSDate() }, endsAt: { $gt: dayStart.toJSDate() },
  }).select("businessId startsAt endsAt").lean()
  const counts = new Map()
  for (const { business, durationMinutes } of items) {
    const id = String(business._id)
    const mine = busy.filter((b) => String(b.businessId) === id)
    const schedule = business.extras?.genderSchedule ?? []
    const audiences = categoryByValue(business.category).features.includes("gender_schedule") && schedule.length ? ["women", "men"] : [null]
    const starts = new Set(audiences.flatMap((a) => freeSlots(business, durationMinutes, dayStart, mine, a)))
    counts.set(id, starts.size)
  }
  return counts
}

// ─── Audit ──────────────────────────────────────────────────────────
export function audit(req, action, target = "", meta = {}) {
  return Audit.create({ actorId: req.user?._id, action, target: String(target), meta }).catch(() => {})
}
