// Turns one beacon into a stored visit record. Pure functions (no I/O), tested
// by tools/test_admin.mjs.

// Crawlers, link previews, uptime checkers and headless browsers.
const BOT_RE =
  /bot|crawl|spider|slurp|preview|fetch|monitor|lighthouse|headless|phantom|puppeteer|playwright|selenium|curl|wget|python|httpclient|axios|node-fetch|go-http|java\/|okhttp|vercel|uptime|pingdom|facebookexternalhit|whatsapp\/|embedly|quora link/i;

function isBot(ua) {
  return !ua || ua.length < 20 || BOT_RE.test(ua);
}

/** The visitor's address: first entry of x-forwarded-for, else x-real-ip. */
function clientIp(headers) {
  const fwd = String(headers["x-forwarded-for"] || "").split(",")[0].trim();
  return fwd || String(headers["x-real-ip"] || "").trim() || "unknown";
}

function clean(value, max, pattern) {
  if (typeof value !== "string") return "";
  const v = value.trim().slice(0, max);
  return pattern && !pattern.test(v) ? "" : v;
}

function decode(value) {
  if (!value) return "";
  try {
    return decodeURIComponent(value);
  } catch {
    return String(value);
  }
}

/** Browser name and major version from the User-Agent. In-app browsers first. */
function browserName(ua) {
  const rules = [
    [/FBAN|FBAV/, "Facebook app"],
    [/Instagram/, "Instagram app"],
    [/\bMessenger/, "Messenger app"],
    [/SamsungBrowser\/(\d+)/, "Samsung Internet"],
    [/EdgA?\/(\d+)|EdgiOS\/(\d+)|Edg\/(\d+)/, "Edge"],
    [/OPR\/(\d+)|OPiOS\/(\d+)/, "Opera"],
    [/vivoBrowser\/(\d+)/, "vivo Browser"],
    [/MiuiBrowser\/(\d+)/, "Mi Browser"],
    [/UCBrowser\/(\d+)/, "UC Browser"],
    [/Firefox\/(\d+)|FxiOS\/(\d+)/, "Firefox"],
    [/CriOS\/(\d+)|Chrome\/(\d+)/, "Chrome"],
    [/Version\/(\d+)[\d.]* (Mobile\/\S+ )?Safari/, "Safari"],
  ];
  for (const [re, name] of rules) {
    const m = re.exec(ua);
    if (m) {
      const version = m.slice(1).find(Boolean);
      return version ? `${name} ${version}` : name;
    }
  }
  return "Unknown";
}

/** OS name; client-hint platformVersion gives the real Windows / Android version. */
function osName(ua, platformVersion) {
  const hint = /^\d+(\.\d+)*$/.test(platformVersion || "") ? Number(platformVersion.split(".")[0]) : NaN;
  let m;
  if (/Windows NT 10/.test(ua)) return hint >= 13 ? "Windows 11" : hint >= 1 ? "Windows 10" : "Windows 10/11";
  if ((m = /Windows NT ([\d.]+)/.exec(ua))) return { "6.3": "Windows 8.1", "6.2": "Windows 8", "6.1": "Windows 7" }[m[1]] || "Windows";
  if ((m = /Android (\d+)/.exec(ua))) return hint > 0 ? `Android ${hint}` : m[1] === "10" ? "Android" : `Android ${m[1]}`;
  if ((m = /(?:iPhone|CPU) OS (\d+)/.exec(ua))) return /iPad/.test(ua) ? `iPadOS ${m[1]}` : `iOS ${m[1]}`;
  if (/Mac OS X/.test(ua)) return hint > 0 ? `macOS ${hint}` : "macOS";
  if (/CrOS/.test(ua)) return "ChromeOS";
  if (/Linux/.test(ua)) return "Linux";
  return "Unknown";
}

function deviceType(ua) {
  if (/iPad|Tablet/.test(ua) || (/Android/.test(ua) && !/Mobile/.test(ua))) return "Tablet";
  if (/Mobi|iPhone|iPod|Android/.test(ua)) return "Mobile";
  return "Desktop";
}

// Samsung model codes → names (region suffixes ignored); unknown codes shown as-is.
const SAMSUNG = {
  S931: "Galaxy S25", S936: "Galaxy S25+", S938: "Galaxy S25 Ultra", S937: "Galaxy S25 Edge", S731: "Galaxy S25 FE",
  S921: "Galaxy S24", S926: "Galaxy S24+", S928: "Galaxy S24 Ultra", S721: "Galaxy S24 FE",
  S911: "Galaxy S23", S916: "Galaxy S23+", S918: "Galaxy S23 Ultra", S711: "Galaxy S23 FE",
  S901: "Galaxy S22", S906: "Galaxy S22+", S908: "Galaxy S22 Ultra",
  G991: "Galaxy S21", G996: "Galaxy S21+", G998: "Galaxy S21 Ultra", G990: "Galaxy S21 FE",
  F966: "Galaxy Z Fold7", F766: "Galaxy Z Flip7", F956: "Galaxy Z Fold6", F741: "Galaxy Z Flip6",
  F946: "Galaxy Z Fold5", F731: "Galaxy Z Flip5",
  A566: "Galaxy A56", A366: "Galaxy A36", A266: "Galaxy A26", A165: "Galaxy A16", A166: "Galaxy A16 5G",
  A556: "Galaxy A55", A356: "Galaxy A35", A256: "Galaxy A25", A155: "Galaxy A15", A156: "Galaxy A15 5G",
  A057: "Galaxy A05s", A055: "Galaxy A05", A546: "Galaxy A54", A346: "Galaxy A34", A245: "Galaxy A24",
  A145: "Galaxy A14", A146: "Galaxy A14 5G", A536: "Galaxy A53", A336: "Galaxy A33", A235: "Galaxy A23",
  A135: "Galaxy A13", A525: "Galaxy A52", A528: "Galaxy A52s", A325: "Galaxy A32", A225: "Galaxy A22",
  A127: "Galaxy A12", A125: "Galaxy A12", A515: "Galaxy A51", A715: "Galaxy A71",
  M556: "Galaxy M55", M356: "Galaxy M35", M156: "Galaxy M15", M346: "Galaxy M34", M146: "Galaxy M14",
};

// iPhones never reveal their model; the screen size narrows it to a family.
const IPHONE_SIZES = {
  "320x568": "SE 1st gen / 5s size", "375x667": "SE / 6–8 size", "414x736": "6–8 Plus size",
  "375x812": "X / XS / 11 Pro / 12–13 mini size", "414x896": "XR / 11 / XS Max / 11 Pro Max size",
  "390x844": "12 / 13 / 14 / 16e size", "428x926": "12–13 Pro Max / 14 Plus size",
  "393x852": "14 Pro / 15 / 15 Pro / 16 size", "430x932": "14 Pro Max / 15 Plus / 15 Pro Max / 16 Plus size",
  "402x874": "16 Pro / 17 / 17 Pro size", "440x956": "16 Pro Max / 17 Pro Max size", "420x912": "Air size",
};

function friendlyModel(model) {
  const m = model.trim();
  const samsung = /^SM-([A-Z]\d{3})/i.exec(m);
  if (samsung) return `Samsung ${SAMSUNG[samsung[1].toUpperCase()] || m}`;
  if (/^Pixel\b/i.test(m)) return `Google ${m}`;
  if (/^V2\d{3}/.test(m)) return `vivo ${m}`; // vivo codes, e.g. V2237 (V27e)
  return m;
}

/** Best available phone/tablet name ("" for desktops / unknown). */
function deviceModel(ua, hintModel, screen) {
  if (hintModel) return friendlyModel(hintModel);
  if (/iPhone/.test(ua)) {
    const m = /^(\d+)x(\d+)$/.exec(screen || "");
    if (!m) return "iPhone";
    const [a, b] = [Number(m[1]), Number(m[2])].sort((x, y) => x - y);
    return IPHONE_SIZES[`${a}x${b}`] ? `iPhone (${IPHONE_SIZES[`${a}x${b}`]})` : "iPhone";
  }
  if (/iPad/.test(ua)) return "iPad";
  const android = /Android [\d.]+; (?:[a-z]{2}[-_][a-z]{2}; )?([^;)]+?)(?: Build\/|\))/i.exec(ua);
  if (android && android[1] !== "K") return friendlyModel(android[1]); // "K": Chrome's frozen placeholder
  return "";
}

/** External referrer as { url, host }; same-site and invalid ones count as direct. */
function referrerSource(referrer, siteHost) {
  if (typeof referrer !== "string" || !referrer) return { url: "", host: "Direct" };
  try {
    const u = new URL(referrer);
    if (u.protocol !== "http:" && u.protocol !== "https:") return { url: "", host: "Direct" };
    const host = u.hostname.replace(/^www\./, "");
    if (host === siteHost.replace(/^www\./, "")) return { url: "", host: "Direct" };
    return { url: referrer.slice(0, 500), host };
  } catch {
    return { url: "", host: "Direct" };
  }
}

/** Small FNV-1a hash for the unique-player key. */
function hash(input) {
  let h = 0x811c9dc5;
  for (let i = 0; i < input.length; i++) {
    h ^= input.charCodeAt(i);
    h = Math.imul(h, 0x01000193);
  }
  return (h >>> 0).toString(36);
}

const VIEW_ID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const viewId = (v) => (typeof v === "string" && VIEW_ID_RE.test(v) ? v.toLowerCase() : null);

/** A visit from a "view" beacon, or null if it shouldn't be counted (bot, bad body). */
function buildVisit({ headers, body, siteHost, now }) {
  const ua = String(headers["user-agent"] || "");
  if (isBot(ua)) return null;
  const id = viewId(body.vid);
  if (!id) return null;
  const ip = clientIp(headers);
  const screen = clean(body.screen, 20, /^\d{2,5}x\d{2,5}$/);
  const ref = referrerSource(body.referrer, siteHost);
  return {
    id,
    ts: now,
    referrer: ref.url,
    source: ref.host,
    ip,
    country: String(headers["x-vercel-ip-country"] || ""),
    region: decode(headers["x-vercel-ip-country-region"]),
    city: decode(headers["x-vercel-ip-city"]),
    lat: String(headers["x-vercel-ip-latitude"] || ""),
    lon: String(headers["x-vercel-ip-longitude"] || ""),
    browser: browserName(ua),
    os: osName(ua, clean(body.platformVersion, 20, /^\d+(\.\d+)*$/)),
    device: deviceType(ua),
    model: deviceModel(ua, clean(body.model, 60, /^[\w .+()/-]+$/), screen),
    screen,
    lang: clean(body.lang, 35, /^[A-Za-z]{2,3}(-[A-Za-z0-9]{2,8})*$/),
    ua: ua.slice(0, 400),
    visitor: hash(`${ip}|${ua}`),
  };
}

/** Most play time one beacon may add (6 hours); larger values are junk. */
const MAX_DELTA_MS = 6 * 3600000;

function parseTimeBeacon(body) {
  if (!body || body.type !== "time") return null;
  const id = viewId(body.vid);
  const d = body.delta;
  if (!id || typeof d !== "number" || !Number.isFinite(d) || d < 0 || d > MAX_DELTA_MS) return null;
  return { id, deltaMs: Math.round(d) };
}

/** Calendar day in Dhaka time, e.g. "2026-12-14". */
function dayKey(ts, timeZone = "Asia/Dhaka") {
  return new Intl.DateTimeFormat("en-CA", { timeZone, year: "numeric", month: "2-digit", day: "2-digit" }).format(ts);
}

/** 850 → "<1s", 42000 → "42s", 134000 → "2m 14s", 5400000 → "1h 30m". */
function formatDuration(ms) {
  if (ms == null || !Number.isFinite(ms)) return "–";
  if (ms < 1000) return "<1s";
  const s = Math.round(ms / 1000);
  if (s < 60) return `${s}s`;
  const m = Math.floor(s / 60);
  if (m < 60) return `${m}m ${s % 60}s`;
  return `${Math.floor(m / 60)}h ${m % 60}m`;
}

module.exports = {
  isBot, clientIp, browserName, osName, deviceType, deviceModel, referrerSource, hash, viewId,
  buildVisit, parseTimeBeacon, dayKey, formatDuration,
};
