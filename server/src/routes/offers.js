import { Router } from "express"
import { z } from "zod"
import { limiter } from "../lib/limits.js"
import { Offer } from "../models.js"
import { CATEGORIES, CITIES, COUNTRY_CODES, HttpError, cityInCountry, ah, badRequest, conflict, parse, requireId } from "../lib/common.js"
import { requireAuth } from "../lib/auth.js"

const r = Router()
r.use(requireAuth)

const out = (o) => ({
  id: String(o._id), category: o.category, city: o.city, country: o.country ?? "MA", serviceName: o.serviceName, proposedPrice: o.proposedPrice,
  preferredDate: o.preferredDate, status: o.status, appointmentAt: o.appointmentAt, location: o.location, proMessage: o.proMessage,
})

r.get("/mine", ah(async (req, res) => {
  const list = await Offer.find({ clientId: req.user._id }).sort({ createdAt: -1 }).limit(100).lean()
  res.json({ offers: list.map(out) })
}))

const createLimiter = limiter(60 * 60_000, 10)

r.post("/", createLimiter, ah(async (req, res) => {
  const body = parse(z.object({
    category: z.enum(CATEGORIES), city: z.enum(CITIES), country: z.enum(COUNTRY_CODES).default("MA"),
    serviceName: z.string().trim().min(2).max(120),
    proposedPrice: z.number().min(1).max(100000),
    preferredDate: z.string().datetime().nullable().optional(),
  }), req.body)
  if (!cityInCountry(body.city, body.country)) throw badRequest("invalid_city")
  const preferredDate = body.preferredDate ? new Date(body.preferredDate) : null
  if (preferredDate && preferredDate <= new Date()) throw badRequest("past_date")
  if ((await Offer.countDocuments({ clientId: req.user._id, status: "open" })) >= 5) throw new HttpError(429, "too_many_offers")
  const o = await Offer.create({ ...body, preferredDate, clientId: req.user._id, clientName: req.user.name || "" })
  res.status(201).json({ offer: out(o) })
}))

r.post("/:id/cancel", ah(async (req, res) => {
  const o = await Offer.findOneAndUpdate({ _id: requireId(req.params.id), clientId: req.user._id, status: "open" }, { $set: { status: "cancelled" } }, { new: true })
  if (!o) throw conflict("cannot_cancel")
  res.json({ offer: out(o) })
}))

export default r
