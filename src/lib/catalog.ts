import { countryOf } from "./countries"
// Must stay in sync with server/src/lib/common.js (the server validates against it).
export const CATEGORIES = ["حلاقة رجالية", "صالون نسائي", "الشعر والتصفيف", "العناية بالبشرة", "الأظافر", "الحمام والسبا", "المكياج"]
/** Moroccan cities (other countries: see countries.ts). */
export const CITIES = countryOf("MA").cities
export const ANY_STYLE = "أي خدمة"
/** Service types offered in the search, per specialty ("" = all specialties). */
export const STYLES_BY_CATEGORY: Record<string, string[]> = {
  "": [ANY_STYLE],
  "حلاقة رجالية": [ANY_STYLE, "قصة كلاسيكية", "فيد", "تحديد اللحية", "حلاقة الراس", "فوطة سخونة", "الشلاغم", "صباغة اللحية", "بروتين", "ليساج", "طيحان الشعر", "سوان الوجه", "مانيكير"],
  "صالون نسائي": [ANY_STYLE, "صباغة", "سيشوار", "قص الشعر", "تسريحة", "حمام بلدي", "حمام الزيت", "بروتين", "ليساج", "ماساج", "سوان ديتوكس"],
  "الشعر والتصفيف": [ANY_STYLE, "قص الشعر", "صباغة", "سيشوار", "كيراتين", "بروتين", "ليساج", "حمام الزيت", "ماسك", "طيحان الشعر"],
  "العناية بالبشرة": [ANY_STYLE, "سوان الوجه", "ماسك", "كوماج", "سوان ديتوكس", "الحلاوة"],
  "الأظافر": [ANY_STYLE, "مانيكير", "باديكير", "جل"],
  "الحمام والسبا": [ANY_STYLE, "حمام بلدي", "الكيس", "تبريمة", "الصابون البلدي", "الغاسول", "ماساج", "ماساج بالزيوت", "حمام الزيت", "سوان ديتوكس"],
  "المكياج": [ANY_STYLE, "ماكياج عروسة", "ماكياج سهرة"],
}

/** Loose Arabic/Latin matching: ignores case, diacritics, hamza forms, ة/ه, ى/ي and the "ال" article. */
export function normalizeText(s: string): string {
  return s.toLowerCase()
    .normalize("NFD").replace(/[̀-ًͯ-ٰٟـ]/g, "")
    .replace(/[أإآٱ]/g, "ا").replace(/ة/g, "ه").replace(/ى/g, "ي").replace(/ؤ/g, "و").replace(/ئ/g, "ي")
    .replace(/(^|\s)ال/g, "$1")
    .replace(/\s+/g, " ").trim()
}
export const DURATIONS = [15, 30, 45, 60, 90, 120, 180, 240]

/**
 * wa.me number (digits with country code) or "" if invalid. Moroccan numbers are stored "0XXXXXXXXX";
 * other countries' numbers "+<code><number>". A local number is read in `country` (default Morocco).
 */
export function waNumber(raw: string | null | undefined, country = "MA"): string {
  const p = String(raw || "").replace(/[^\d+]/g, "").replace(/^00/, "+")
  const ma = (x: string) => { if (/^[5-7]\d{8}$/.test(x)) x = "0" + x; return /^0[5-7]\d{8}$/.test(x) ? "212" + x.slice(1) : "" }
  if (p.startsWith("+212")) return ma("0" + p.slice(4))
  if (p.startsWith("+")) return /^\+[1-9]\d{7,14}$/.test(p) ? p.slice(1) : ""
  const c = countryOf(country)
  if (c.code === "MA") return ma(p)
  const local = p.replace(/^0+/, "")
  return /^\d{6,12}$/.test(local) ? c.dial + local : ""
}

export function waLink(phone: string | null | undefined, text: string, country = "MA"): string {
  const n = waNumber(phone, country)
  return n ? `https://wa.me/${n}?text=${encodeURIComponent(text)}` : ""
}

export const isValidPhone = (p: string, country = "MA") => waNumber(p, country) !== ""
