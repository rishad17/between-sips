// Admin login for /admin. The session cookie holds an HMAC derived from
// ADMIN_PASSWORD (set in Vercel → Settings → Environment Variables), so changing
// the password logs every browser out. The same cookie keeps the owner's own
// plays out of the log.
const { createHmac, timingSafeEqual } = require("node:crypto");

const SESSION_COOKIE = "bs_admin";
const SESSION_MAX_AGE = 180 * 86400;

function password() {
  const p = process.env.ADMIN_PASSWORD;
  return p && p.length >= 8 ? p : null;
}

const digest = (value, key) => createHmac("sha256", key).update(value).digest();

function sessionToken() {
  const p = password();
  return p ? digest("between-sips-admin-session-v1", p).toString("base64url") : null;
}

function readCookie(header, name) {
  for (const part of String(header || "").split(";")) {
    const i = part.indexOf("=");
    if (i > 0 && part.slice(0, i).trim() === name) return part.slice(i + 1).trim();
  }
  return "";
}

function isValidSession(cookieHeader) {
  const expected = sessionToken();
  const token = readCookie(cookieHeader, SESSION_COOKIE);
  if (!expected || !token) return false;
  const a = Buffer.from(token);
  const b = Buffer.from(expected);
  return a.length === b.length && timingSafeEqual(a, b);
}

/** Constant-time check (both sides hashed so the lengths always match). */
function checkPassword(attempt) {
  const p = password();
  if (!p || typeof attempt !== "string") return false;
  return timingSafeEqual(digest(attempt, "pw"), digest(p, "pw"));
}

function sessionCookie(token) {
  return `${SESSION_COOKIE}=${token}; Path=/; HttpOnly; Secure; SameSite=Lax; Max-Age=${SESSION_MAX_AGE}`;
}

const clearCookie = `${SESSION_COOKIE}=; Path=/; HttpOnly; Secure; SameSite=Lax; Max-Age=0`;

module.exports = { adminConfigured: () => password() !== null, sessionToken, isValidSession, checkPassword, sessionCookie, clearCookie };
