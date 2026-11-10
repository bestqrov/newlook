import crypto from "node:crypto"
import { Device } from "../models.js"

/**
 * Firebase Cloud Messaging (HTTP v1). Enabled when FIREBASE_SERVICE_ACCOUNT holds the
 * service-account JSON (raw or base64). Without it every send is a silent no-op.
 * Sending never throws: a failed notification must not break a booking.
 */

let account
function serviceAccount() {
  if (account !== undefined) return account
  const raw = (process.env.FIREBASE_SERVICE_ACCOUNT ?? "").trim()
  account = null
  if (!raw) return account
  try {
    const json = JSON.parse(raw.startsWith("{") ? raw : Buffer.from(raw, "base64").toString("utf8"))
    if (json.client_email && json.private_key && json.project_id) account = json
    else console.error("[push] FIREBASE_SERVICE_ACCOUNT is missing client_email/private_key/project_id")
  } catch {
    console.error("[push] FIREBASE_SERVICE_ACCOUNT is not valid JSON")
  }
  return account
}

export const pushEnabled = () => transport !== fcmTransport || !!serviceAccount()

let cached = { token: "", exp: 0 }
async function accessToken(sa) {
  if (cached.token && cached.exp > Date.now() + 60_000) return cached.token
  const now = Math.floor(Date.now() / 1000)
  const b64 = (o) => Buffer.from(JSON.stringify(o)).toString("base64url")
  const unsigned = `${b64({ alg: "RS256", typ: "JWT" })}.${b64({
    iss: sa.client_email, scope: "https://www.googleapis.com/auth/firebase.messaging",
    aud: "https://oauth2.googleapis.com/token", iat: now, exp: now + 3600,
  })}`
  const signature = crypto.createSign("RSA-SHA256").update(unsigned).sign(sa.private_key, "base64url")
  const res = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "content-type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({ grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer", assertion: `${unsigned}.${signature}` }),
  })
  if (!res.ok) throw new Error(`oauth ${res.status}`)
  const data = await res.json()
  cached = { token: data.access_token, exp: Date.now() + (data.expires_in ?? 3600) * 1000 }
  return cached.token
}

/** @returns {"ok" | "invalid" | "error"} */
async function fcmTransport(token, { title, body, data }) {
  const sa = serviceAccount()
  if (!sa) return "ok"
  const res = await fetch(`https://fcm.googleapis.com/v1/projects/${sa.project_id}/messages:send`, {
    method: "POST",
    headers: { authorization: `Bearer ${await accessToken(sa)}`, "content-type": "application/json" },
    body: JSON.stringify({
      message: {
        token,
        notification: { title, body },
        data,
        android: { priority: "high", notification: { channel_id: "newlook", sound: "default", color: "#46085C" } },
      },
    }),
  })
  if (res.ok) return "ok"
  const text = await res.text().catch(() => "")
  if (res.status === 404 || /UNREGISTERED|registration-token-not-registered/.test(text)) return "invalid"
  if (res.status === 400 && /INVALID_ARGUMENT/.test(text) && /token/i.test(text)) return "invalid"
  console.error(`[push] FCM ${res.status}: ${text.slice(0, 200)}`)
  return "error"
}

let transport = fcmTransport
/** Tests: replace the network transport. Pass null to restore FCM. */
export function setPushTransport(fn) { transport = fn ?? fcmTransport }

/** Sends one notification; dead tokens are forgotten. Never throws. */
export async function sendPush(token, message) {
  if (!token || !pushEnabled()) return
  try {
    const data = Object.fromEntries(Object.entries(message.data ?? {}).map(([k, v]) => [k, String(v)]))
    const result = await transport(token, { ...message, data })
    if (result === "invalid") await Device.deleteOne({ token })
  } catch (e) {
    console.error("[push]", e.message)
  }
}
