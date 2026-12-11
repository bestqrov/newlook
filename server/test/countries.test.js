import { test } from "node:test"
import assert from "node:assert/strict"
import { CITIES, cityInCountry, countryOf, normalizePhone } from "../src/lib/common.js"

test("Moroccan phones keep the 0XXXXXXXXX format", () => {
  assert.equal(normalizePhone("06 12 34 56 78"), "0612345678")
  assert.equal(normalizePhone("+212612345678", "SA"), "0612345678")
  assert.equal(normalizePhone("0412345678"), null)
})

test("other countries' phones become +<code><number>", () => {
  assert.equal(normalizePhone("050 123 4567", "SA"), "+966501234567")
  assert.equal(normalizePhone("00971501234567", "MA"), "+971501234567")
  assert.equal(normalizePhone("12", "AE"), null)
})

test("cities belong to their country", () => {
  assert.ok(cityInCountry("دبي", "AE"))
  assert.ok(!cityInCountry("دبي", "MA"))
  assert.ok(cityInCountry("الدار البيضاء", undefined))
  assert.ok(cityInCountry("مدينة أخرى", "QA"))
  assert.equal(countryOf("SA").currency, "ريال سعودي")
  assert.ok(CITIES.includes("الرياض"))
})
