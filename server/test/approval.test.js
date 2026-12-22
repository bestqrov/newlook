import { test, before, after } from "node:test"
import assert from "node:assert/strict"
import mongoose from "mongoose"
import { startServer, stopServer, client } from "./helpers.js"

before(startServer)
after(stopServer)

const users = () => mongoose.connection.collection("users")

test("new account waits for validation, then can log in once approved", async () => {
  const c = client()
  const reg = await c("/api/auth/register", { body: { email: "new@t.ma", password: "password123", name: "N" } })
  assert.equal(reg.status, 201)
  assert.equal(reg.data.pending, true)
  assert.equal((await c("/api/auth/me")).data.user, null)
  const l1 = await c("/api/auth/login", { body: { email: "new@t.ma", password: "password123" } })
  assert.equal(l1.status, 403); assert.equal(l1.data.error, "account_pending")
  await users().updateOne({ email: "new@t.ma" }, { $set: { status: "approved" } })
  const l2 = await c("/api/auth/login", { body: { email: "new@t.ma", password: "password123" } })
  assert.equal(l2.status, 200)
  assert.equal((await c("/api/auth/me")).data.user.email, "new@t.ma")
})

test("rejected account cannot log in; legacy account without status still can", async () => {
  const c = client()
  await c("/api/auth/register", { body: { email: "rej@t.ma", password: "password123" } })
  await users().updateOne({ email: "rej@t.ma" }, { $set: { status: "rejected" } })
  const l = await c("/api/auth/login", { body: { email: "rej@t.ma", password: "password123" } })
  assert.equal(l.data.error, "account_rejected")
  await c("/api/auth/register", { body: { email: "old@t.ma", password: "password123" } })
  await users().updateOne({ email: "old@t.ma" }, { $unset: { status: "" } })
  assert.equal((await c("/api/auth/login", { body: { email: "old@t.ma", password: "password123" } })).status, 200)
})

test("validation routes are admin-only", async () => {
  const r = await client()("/api/admin/users")
  assert.equal(r.status, 401)
})

test("admin without 2FA logs in with password only and reaches admin routes", async () => {
  const bcrypt = (await import("bcryptjs")).default
  await users().insertOne({ email: "boss@t.ma", passwordHash: await bcrypt.hash("password12345", 4), role: "admin", totpEnabled: false, tokenVersion: 0, failedLogins: 0, name: "A" })
  const c = client()
  const l = await c("/api/auth/login", { body: { email: "boss@t.ma", password: "password12345" } })
  assert.equal(l.status, 200); assert.equal(l.data.user.role, "admin")
  assert.equal((await c("/api/admin/users")).status, 200)
})
