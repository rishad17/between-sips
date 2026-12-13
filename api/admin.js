// /admin (rewritten here by vercel.json) - the private visitor log for the web
// game. GET shows the login form or the dashboard; POST logs in or out.
const { configured } = require("./_lib/redis");
const auth = require("./_lib/auth");
const store = require("./_lib/store");
const { clientIp, dayKey, formatDuration } = require("./_lib/visit");

const RANGES = [
  { days: 1, label: "Today" },
  { days: 7, label: "7 days" },
  { days: 30, label: "30 days" },
  { days: 90, label: "90 days" },
];
const TZ = "Asia/Dhaka";

const esc = (s) =>
  String(s ?? "").replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" })[c]);

function send(res, status, html, extraHeaders = {}) {
  res.statusCode = status;
  res.setHeader("Content-Type", "text/html; charset=utf-8");
  res.setHeader("Cache-Control", "no-store");
  res.setHeader("X-Robots-Tag", "noindex, nofollow");
  res.setHeader("X-Frame-Options", "DENY");
  res.setHeader("Referrer-Policy", "no-referrer");
  for (const [k, v] of Object.entries(extraHeaders)) res.setHeader(k, v);
  res.end(html);
}

function redirect(res, location, cookie) {
  res.statusCode = 303;
  res.setHeader("Location", location);
  res.setHeader("Cache-Control", "no-store");
  if (cookie) res.setHeader("Set-Cookie", cookie);
  res.end();
}

async function readForm(req) {
  if (req.body && typeof req.body === "object" && !Buffer.isBuffer(req.body)) return req.body;
  let text = typeof req.body === "string" ? req.body : Buffer.isBuffer(req.body) ? req.body.toString("utf8") : "";
  if (!text && req.body === undefined) {
    for await (const chunk of req) {
      text += chunk;
      if (text.length > 4000) break;
    }
  }
  return Object.fromEntries(new URLSearchParams(text));
}

module.exports = async function handler(req, res) {
  try {
    if (!auth.adminConfigured()) {
      return send(res, 200, page(notice("Set a password first",
        "In Vercel, open the <b>between-sips</b> project → Settings → Environment Variables, add <code>ADMIN_PASSWORD</code> (8+ characters), then redeploy.")));
    }
    if (req.method === "POST") return await post(req, res);
    if (!auth.isValidSession(req.headers.cookie)) return send(res, 200, page(loginForm("")));
    if (!configured()) {
      return send(res, 200, page(notice("Connect the database",
        "In Vercel, open Storage → Create Database → Redis (or Upstash), connect it to the <b>between-sips</b> project, then redeploy. Plays are logged from then on.") + logoutForm()));
    }
    const url = new URL(req.url, "http://x");
    const range = RANGES.find((r) => String(r.days) === url.searchParams.get("range"))?.days ?? 7;
    const ip = url.searchParams.get("ip") || "";
    let visits;
    try {
      visits = await store.loadVisits(range);
    } catch (err) {
      console.error("[admin] load failed", err && err.message);
      return send(res, 200, page(notice("Couldn't load visits", "The database didn't respond. Refresh to try again.") + logoutForm()));
    }
    return send(res, 200, page(dashboard(visits, range, ip)));
  } catch (err) {
    console.error("[admin]", err && err.message);
    return send(res, 500, page(notice("Something went wrong", "Refresh to try again.")));
  }
};

async function post(req, res) {
  const form = await readForm(req);
  if (form.action === "logout") return redirect(res, "/admin", auth.clearCookie);
  const ip = clientIp(req.headers);
  if (configured() && (await store.loginBlocked(ip))) return send(res, 429, page(loginForm("Too many attempts. Try again in 15 minutes.")));
  if (!auth.checkPassword(form.password)) {
    if (configured()) await store.noteFailedLogin(ip);
    return send(res, 401, page(loginForm("Wrong password.")));
  }
  return redirect(res, "/admin", auth.sessionCookie(auth.sessionToken()));
}

// --- Views ------------------------------------------------------------------

function page(body) {
  return `<!DOCTYPE html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<meta name="robots" content="noindex,nofollow"><title>Players · Between Sips</title>
<link rel="icon" href="/index.icon.png">
<style>
:root{--bg:#1a110d;--panel:#26180f;--line:#4a3424;--fg:#f8edda;--muted:#cdb89c;--subtle:#8f7a63;--gold:#dcae6a;--soft:rgba(220,174,106,.16)}
*{box-sizing:border-box}body{margin:0;background:var(--bg);color:var(--fg);font:15px/1.5 system-ui,-apple-system,Segoe UI,sans-serif}
main{max-width:1200px;margin:0 auto;padding:40px 20px 80px}a{color:inherit}
h1{font:italic 400 44px/1.1 Georgia,serif;margin:0}h2{font:400 22px Georgia,serif;margin:0 0 14px}
.eyebrow{color:var(--gold);letter-spacing:.14em;text-transform:uppercase;font-size:12px;margin:0 0 8px}
.label{color:var(--subtle);font-size:12px;letter-spacing:.08em;text-transform:uppercase}
.bar{display:flex;flex-wrap:wrap;gap:12px;align-items:center;justify-content:space-between;margin:28px 0}
.pills{display:flex;flex-wrap:wrap;gap:8px}.pill{border:1px solid var(--line);border-radius:999px;padding:6px 14px;text-decoration:none;color:var(--muted)}
.pill[aria-current]{background:var(--fg);color:var(--bg);border-color:var(--fg)}
.card{background:var(--panel);border:1px solid var(--line);border-radius:14px;padding:18px}
.tiles{display:grid;grid-template-columns:repeat(auto-fit,minmax(200px,1fr));gap:14px}.tile b{display:block;font:400 38px Georgia,serif;margin-top:6px}
.grid{display:grid;grid-template-columns:repeat(auto-fit,minmax(300px,1fr));gap:14px;margin-top:14px}
ul.top{list-style:none;margin:0;padding:0}ul.top li{position:relative;display:flex;justify-content:space-between;gap:10px;padding:5px 9px;border-radius:7px;font-size:14px}
ul.top li i{position:absolute;inset:0 auto 0 0;background:var(--soft);border-radius:7px}ul.top span{position:relative}ul.top .n{font-family:ui-monospace,monospace;font-size:12px}
.chart{display:flex;align-items:flex-end;gap:2px;height:150px;margin-top:10px}.chart div{flex:1;background:var(--gold);opacity:.8;border-radius:3px 3px 0 0;min-height:1px}
.chart div:hover{opacity:1}.axis{display:flex;gap:2px;margin-top:6px}.axis span{flex:1;text-align:center;font-size:10px;color:var(--subtle)}
.table{overflow-x:auto;border:1px solid var(--line);border-radius:14px}table{width:100%;min-width:1000px;border-collapse:collapse;font-size:14px}
th{background:var(--panel);text-align:left;padding:10px 12px;font-weight:500}td{padding:8px 12px;border-top:1px solid var(--line);vertical-align:top;color:var(--muted)}
td small{display:block;color:var(--subtle);font-size:12px}.mono{font-family:ui-monospace,monospace;font-size:12px;color:var(--fg)}
button,input{font:inherit}input{background:var(--bg);border:1px solid var(--line);color:var(--fg);border-radius:9px;padding:10px 12px;width:100%}
button{background:var(--gold);color:var(--bg);border:0;border-radius:999px;padding:10px 22px;cursor:pointer;font-weight:600}
.link{background:none;color:var(--subtle);padding:0;font-weight:400}.link:hover{color:var(--fg)}.err{color:#f0a08a}
section{margin-top:36px}
</style></head><body><main>
<p class="eyebrow">Private</p><h1>Between Sips · Players</h1>
${body}
</main></body></html>`;
}

function notice(title, html) {
  return `<div class="card" style="max-width:560px;margin-top:28px"><h2>${esc(title)}</h2><p style="color:var(--muted);margin:0">${html}</p></div>`;
}

function loginForm(error) {
  return `<form method="post" action="/admin" class="card" style="max-width:380px;margin-top:28px">
<label class="label" for="pw">Password</label>
<input id="pw" name="password" type="password" autocomplete="current-password" required autofocus style="margin:8px 0 14px">
${error ? `<p class="err" style="margin:0 0 12px">${esc(error)}</p>` : ""}
<button type="submit">Log in</button></form>`;
}

function logoutForm() {
  return `<form method="post" action="/admin" style="margin-top:18px"><input type="hidden" name="action" value="logout"><button class="link" type="submit">Log out</button></form>`;
}

const regionNames = new Intl.DisplayNames(["en"], { type: "region" });
function countryName(code) {
  if (!/^[A-Z]{2}$/.test(code)) return code || "Unknown";
  const flag = String.fromCodePoint(...[...code].map((c) => 0x1f1a5 + c.charCodeAt(0)));
  try {
    return `${flag} ${regionNames.of(code) || code}`;
  } catch {
    return code;
  }
}

const timeFmt = new Intl.DateTimeFormat("en-GB", { timeZone: TZ, day: "numeric", month: "short", hour: "2-digit", minute: "2-digit" });
const shortDay = (day) => new Date(`${day}T12:00:00Z`).toLocaleDateString("en-GB", { day: "numeric", month: "short", timeZone: "UTC" });

function ranked(visits, key, format = (s) => s) {
  const counts = new Map();
  for (const v of visits) {
    const k = v[key] || "Unknown";
    counts.set(k, (counts.get(k) || 0) + 1);
  }
  const rows = [...counts].sort((a, b) => b[1] - a[1]);
  const shown = rows.slice(0, 8);
  const max = Math.max(1, ...shown.map((r) => r[1]));
  if (!shown.length) return `<p style="color:var(--subtle);font-size:14px;margin:0">No plays yet.</p>`;
  return `<ul class="top">${shown
    .map(([name, n]) => `<li><i style="width:${(n / max) * 100}%"></i><span title="${esc(name)}">${esc(format(name))}</span><span class="n">${n}</span></li>`)
    .join("")}${rows.length > 8 ? `<li style="color:var(--subtle);font-size:12px">+${rows.length - 8} more</li>` : ""}</ul>`;
}

function dashboard(all, range, ipFilter) {
  const qs = (extra) => `?${new URLSearchParams({ range: String(range), ...extra })}`;
  const timed = all.filter((v) => v.durationMs != null);
  const players = new Set(all.map((v) => v.visitor)).size;
  const avg = timed.length ? timed.reduce((s, v) => s + v.durationMs, 0) / timed.length : null;
  const total = timed.reduce((s, v) => s + v.durationMs, 0);

  // Plays per day (Dhaka time), oldest first.
  const days = [];
  for (let i = range - 1; i >= 0; i--) days.push(dayKey(Date.now() - i * 86400000));
  const perDay = new Map([...new Set(days)].map((d) => [d, 0]));
  for (const v of all) {
    const d = dayKey(v.ts);
    if (perDay.has(d)) perDay.set(d, perDay.get(d) + 1);
  }
  const dayRows = [...perDay];
  const peak = Math.max(1, ...dayRows.map((d) => d[1]));
  const every = Math.ceil(dayRows.length / 8);
  const chart =
    range > 1
      ? `<section class="card"><div style="display:flex;justify-content:space-between"><h2>Game opens per day</h2><span class="label">peak ${peak}</span></div>
<div class="chart">${dayRows.map(([d, n]) => `<div title="${esc(shortDay(d))}: ${n}" style="height:${n ? Math.max(2, (n / peak) * 100) : 0.7}%"></div>`).join("")}</div>
<div class="axis">${dayRows.map(([d], i) => `<span>${i % every === 0 ? esc(shortDay(d)) : ""}</span>`).join("")}</div></section>`
      : "";

  const recent = ipFilter ? all.filter((v) => v.ip === ipFilter) : all;
  const rows = recent
    .slice(0, 500)
    .map((v) => {
      const place = [v.city, v.region, v.country && countryName(v.country)].filter(Boolean).join(", ") || "Unknown";
      const map = v.lat && v.lon ? ` <a href="https://www.openstreetmap.org/?mlat=${esc(v.lat)}&mlon=${esc(v.lon)}#map=10/${esc(v.lat)}/${esc(v.lon)}" target="_blank" rel="noreferrer noopener" style="color:var(--subtle);font-size:12px" title="Approximate (city-level) position">map</a>` : "";
      return `<tr><td style="white-space:nowrap">${esc(timeFmt.format(v.ts))}</td>
<td style="white-space:nowrap"><a class="mono" href="${esc(qs({ ip: v.ip }))}" title="Show only this IP">${esc(v.ip)}</a>
 <a href="https://ipinfo.io/${encodeURIComponent(v.ip)}" target="_blank" rel="noreferrer noopener" style="color:var(--subtle)" title="Look up ISP / organisation">↗</a></td>
<td>${esc(place)}${map}</td>
<td style="white-space:nowrap">${esc(v.device)}${v.model ? `<small>${esc(v.model)}</small>` : ""}${v.screen ? `<small>${esc(v.screen)}</small>` : ""}</td>
<td style="white-space:nowrap">${esc(v.browser)}<small>${esc(v.os)}</small></td>
<td style="white-space:nowrap" title="${v.durationMs == null ? "Not reported yet (or they left within a second)" : "Active play time"}">${v.durationMs == null ? `<span style="color:var(--subtle)">–</span>` : esc(formatDuration(v.durationMs))}</td>
<td style="max-width:200px;overflow:hidden;text-overflow:ellipsis;white-space:nowrap">${v.referrer ? `<a href="${esc(v.referrer)}" target="_blank" rel="noreferrer noopener">${esc(v.source)}</a>` : `<span style="color:var(--subtle)">Direct</span>`}</td></tr>`;
    })
    .join("");

  const filterNote = ipFilter
    ? `<p style="color:var(--muted);margin:0">Only <span class="mono">${esc(ipFilter)}</span> · ${recent.length} opens · total play time <b>${esc(formatDuration(recent.reduce((s, v) => s + (v.durationMs || 0), 0)))}</b> · <a href="${esc(qs({}))}">show all</a></p>`
    : "";

  return `<div class="bar"><nav class="pills" aria-label="Time range">${RANGES.map(
    (r) => `<a class="pill" href="?range=${r.days}"${r.days === range ? ' aria-current="page"' : ""}>${r.label}</a>`,
  ).join("")}</nav>${logoutForm().replace('style="margin-top:18px"', "")}</div>
<div class="tiles">
<div class="card tile"><span class="label">Game opens</span><b>${all.length.toLocaleString("en-US")}${all.length >= store.MAX_LOADED ? "+" : ""}</b></div>
<div class="card tile"><span class="label">Unique players</span><b>${players.toLocaleString("en-US")}</b></div>
<div class="card tile"><span class="label">Avg. play time</span><b>${esc(formatDuration(avg))}</b></div>
<div class="card tile"><span class="label">Total play time</span><b>${esc(formatDuration(total || null))}</b></div>
</div>
${chart ? `<section>${chart}</section>` : ""}
<div class="grid">
<div class="card"><h2 class="label">Countries</h2>${ranked(all, "country", countryName)}</div>
<div class="card"><h2 class="label">Phones &amp; tablets</h2>${ranked(all.filter((v) => v.model), "model")}</div>
<div class="card"><h2 class="label">Devices</h2>${ranked(all, "device")}</div>
<div class="card"><h2 class="label">Browsers</h2>${ranked(all, "browser")}</div>
<div class="card"><h2 class="label">Operating systems</h2>${ranked(all, "os")}</div>
<div class="card"><h2 class="label">Referrers</h2>${ranked(all, "source")}</div>
</div>
<section><div style="display:flex;flex-wrap:wrap;justify-content:space-between;align-items:baseline;gap:10px;margin-bottom:12px">
<h2 style="margin:0">Recent plays <span class="mono" style="color:var(--subtle)">${recent.length}</span></h2>${filterNote}</div>
${recent.length ? `<div class="table"><table><thead><tr>${["Time", "IP", "Location", "Device", "Browser · OS", "Play time", "Referrer"]
    .map((h) => `<th class="label">${h}</th>`)
    .join("")}</tr></thead><tbody>${rows}</tbody></table></div>` : `<p style="color:var(--subtle)">No plays in this range yet.</p>`}
</section>`;
}
