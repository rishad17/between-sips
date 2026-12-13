// POST /api/track - beacons from the game page (tools/web_head.html): a "view"
// when the game opens and "time" updates with the active play time. Always
// answers 204 so visitors never see errors. The owner's browser (logged in
// at /admin) isn't counted.
const { configured } = require("./_lib/redis");
const { isValidSession } = require("./_lib/auth");
const { recordVisit, recordTime } = require("./_lib/store");
const { buildVisit, parseTimeBeacon } = require("./_lib/visit");

async function readBody(req) {
  if (typeof req.body === "string") return req.body;
  if (req.body && typeof req.body === "object" && !Buffer.isBuffer(req.body)) return JSON.stringify(req.body);
  if (Buffer.isBuffer(req.body)) return req.body.toString("utf8");
  let text = "";
  for await (const chunk of req) {
    text += chunk;
    if (text.length > 4000) break;
  }
  return text;
}

module.exports = async function handler(req, res) {
  res.statusCode = 204;
  res.setHeader("Cache-Control", "no-store");
  try {
    if (req.method !== "POST" || !configured()) return res.end();
    const host = String(req.headers.host || "");
    const origin = req.headers.origin;
    if (origin && new URL(origin).host !== host) return res.end(); // only this site's own page
    if (isValidSession(req.headers.cookie)) return res.end();

    const text = await readBody(req);
    if (!text || text.length > 2000) return res.end();
    const body = JSON.parse(text);
    if (!body || typeof body !== "object") return res.end();

    if (body.type === "time") {
      const t = parseTimeBeacon(body);
      if (t) await recordTime(t.id, t.deltaMs);
      return res.end();
    }
    const visit = buildVisit({ headers: req.headers, body, siteHost: host.split(":")[0], now: Date.now() });
    if (visit) await recordVisit(visit);
  } catch (err) {
    console.error("[track]", err && err.message);
  }
  res.end();
};
