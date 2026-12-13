// Tests the web visitor log (api/track.js, api/admin.js) against a small
// in-memory stand-in for the database (Upstash REST, then REDIS_URL over TCP).
// Run:  node tools/test_admin.mjs
import assert from "node:assert/strict";
import { createServer } from "node:http";
import { createRequire } from "node:module";
import { Readable } from "node:stream";

const require = createRequire(import.meta.url);

// --- Fake Upstash -------------------------------------------------------------
const kv = new Map(); // key -> string | Map(member->score)
function run([cmd, ...a]) {
  switch (cmd) {
    case "ZADD": { const z = kv.get(a[0]) || new Map(); z.set(a[2], Number(a[1])); kv.set(a[0], z); return 1; }
    case "ZREMRANGEBYSCORE": { const z = kv.get(a[0]); let n = 0; if (z) for (const [m, s] of z) if (s >= Number(a[1]) && s <= Number(a[2])) { z.delete(m); n++; } return n; }
    case "ZRANGE": { // key max min BYSCORE REV LIMIT off count
      const z = kv.get(a[0]) || new Map(); const max = a[1] === "+inf" ? Infinity : Number(a[1]); const min = Number(a[2]);
      return [...z].filter(([, s]) => s >= min && s <= max).sort((x, y) => y[1] - x[1]).slice(Number(a[6]), Number(a[6]) + Number(a[7])).map(([m]) => m);
    }
    case "SET": { if (a.includes("NX") && kv.has(a[0])) return null; kv.set(a[0], String(a[1])); return "OK"; }
    case "EXISTS": return kv.has(a[0]) ? 1 : 0;
    case "INCRBY": { const v = Number(kv.get(a[0]) || 0) + Number(a[1]); kv.set(a[0], String(v)); return v; }
    case "INCR": { const v = Number(kv.get(a[0]) || 0) + 1; kv.set(a[0], String(v)); return v; }
    case "EXPIRE": return 1;
    case "GET": return kv.get(a[0]) ?? null;
    case "MGET": return a.map((k) => kv.get(k) ?? null);
    default: return { error: `unsupported ${cmd}` };
  }
}
// Mode 1 (default): Upstash REST. Mode 2 (--tcp): a REDIS_URL server speaking
// RESP, like the Redis database Vercel Storage creates. The script runs itself
// again in --tcp mode at the end.
const TCP = process.argv.includes("--tcp");
const CRLF = String.fromCharCode(13, 10);
let server;
if (!TCP) {
  server = createServer((req, res) => {
    let body = "";
    req.on("data", (c) => (body += c));
    req.on("end", () => {
      assert.equal(req.headers.authorization, "Bearer test-token");
      const out = JSON.parse(body).map((c) => { const r = run(c); return r && r.error ? r : { result: r }; });
      res.setHeader("Content-Type", "application/json");
      res.end(JSON.stringify(out));
    });
  });
  await new Promise((r) => server.listen(0, "127.0.0.1", r));
  process.env.UPSTASH_REDIS_REST_URL = `http://127.0.0.1:${server.address().port}`;
  process.env.UPSTASH_REDIS_REST_TOKEN = "test-token";
} else {
  const { createServer: createTcp } = await import("node:net");
  const enc = (v) =>
    v === null ? `$-1${CRLF}`
    : Array.isArray(v) ? `*${v.length}${CRLF}${v.map(enc).join("")}`
    : typeof v === "number" ? `:${v}${CRLF}`
    : v && v.error ? `-ERR ${v.error}${CRLF}`
    : v === "OK" ? `+OK${CRLF}`
    : `$${Buffer.byteLength(String(v))}${CRLF}${v}${CRLF}`;
  // Reads one "*N / $len arg" command from the buffer: [args, rest] or null.
  const readCommand = (buf) => {
    let p = buf.indexOf(CRLF);
    if (buf[0] !== 42 || p < 0) return null; // 42 = "*"
    const n = Number(buf.toString("utf8", 1, p));
    p += 2;
    const args = [];
    for (let i = 0; i < n; i++) {
      const e = buf.indexOf(CRLF, p);
      if (e < 0) return null;
      const len = Number(buf.toString("utf8", p + 1, e));
      if (buf.length < e + 2 + len + 2) return null;
      args.push(buf.toString("utf8", e + 2, e + 2 + len));
      p = e + 2 + len + 2;
    }
    return [args, buf.subarray(p)];
  };
  server = createTcp((sock) => {
    let buf = Buffer.alloc(0);
    let authed = false;
    sock.on("data", (d) => {
      buf = Buffer.concat([buf, d]);
      for (let c = readCommand(buf); c; c = readCommand(buf)) {
        const [args, rest] = c;
        buf = rest;
        if (args[0] === "AUTH") {
          authed = args[1] === "default" && args[2] === "s3cret";
          sock.write(authed ? `+OK${CRLF}` : `-WRONGPASS bad password${CRLF}`);
        } else if (!authed) {
          sock.write(`-NOAUTH Authentication required${CRLF}`);
        } else {
          sock.write(enc(run(args)));
        }
      }
    });
  });
  await new Promise((r) => server.listen(0, "127.0.0.1", r));
  process.env.REDIS_URL = `redis://default:s3cret@127.0.0.1:${server.address().port}`;
}
process.env.ADMIN_PASSWORD = "correct horse battery";

const track = require("../api/track.js");
const admin = require("../api/admin.js");
const v = require("../api/_lib/visit.js");

// --- Fake Vercel req/res -------------------------------------------------------
async function call(handler, { method = "GET", url = "/", headers = {}, body } = {}) {
  const req = Readable.from(body === undefined ? [] : [body]);
  Object.assign(req, { method, url, headers: { host: "between-sips-gamma.vercel.app", ...headers }, body });
  const res = { statusCode: 200, headers: {}, body: "", setHeader(k, val) { this.headers[k.toLowerCase()] = val; }, end(b) { this.body = b ?? ""; } };
  await handler(req, res);
  return res;
}
const V27E = "Mozilla/5.0 (Linux; Android 10; K) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Mobile Safari/537.36";
const IPHONE = "Mozilla/5.0 (iPhone; CPU iPhone OS 18_1 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.1 Mobile/15E148 Safari/604.1";
const WIN = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36 Edg/131.0.0.0";
const id1 = "11111111-1111-4111-8111-111111111111";
const id2 = "22222222-2222-4222-8222-222222222222";
let passed = 0;
const test = async (name, fn) => { await fn(); passed++; console.log(`  [ok] ${name}`); };

await test("parses browsers, systems and devices", () => {
  assert.equal(v.browserName(V27E), "Chrome 131");
  assert.equal(v.browserName(WIN), "Edge 131");
  assert.equal(v.browserName(IPHONE), "Safari 18");
  assert.equal(v.osName(V27E, "14.0.0"), "Android 14");
  assert.equal(v.osName(WIN, "15.0.0"), "Windows 11");
  assert.equal(v.osName(IPHONE, ""), "iOS 18");
  assert.equal(v.deviceType(V27E), "Mobile");
  assert.equal(v.deviceType(WIN), "Desktop");
  assert.equal(v.deviceModel(V27E, "V2237", ""), "vivo V2237");
  assert.equal(v.deviceModel(V27E, "SM-S928B", ""), "Samsung Galaxy S24 Ultra");
  assert.equal(v.deviceModel(IPHONE, "", "393x852"), "iPhone (14 Pro / 15 / 15 Pro / 16 size)");
  assert.equal(v.isBot("curl/8.4.0"), true);
  assert.equal(v.isBot(V27E), false);
});

await test("a game open is logged with IP, place, device and phone model", async () => {
  const r = await call(track, {
    method: "POST", url: "/api/track",
    headers: { "user-agent": V27E, "x-forwarded-for": "103.1.2.3, 10.0.0.1", "x-vercel-ip-country": "BD", "x-vercel-ip-city": "Dhaka", origin: "https://between-sips-gamma.vercel.app" },
    body: JSON.stringify({ vid: id1, path: "/", screen: "412x915", lang: "en-US", model: "V2237", platformVersion: "14.0.0" }),
  });
  assert.equal(r.statusCode, 204);
  const [stored] = [...kv.get("bs:visits").keys()].map((s) => JSON.parse(s));
  assert.equal(stored.ip, "103.1.2.3");
  assert.equal(stored.city, "Dhaka");
  assert.equal(stored.model, "vivo V2237");
  assert.equal(stored.os, "Android 14");
});

await test("play time adds up; unknown ids and junk are ignored", async () => {
  const beacon = (body) => call(track, { method: "POST", url: "/api/track", headers: { "user-agent": V27E }, body: JSON.stringify(body) });
  await beacon({ type: "time", vid: id1, delta: 60000 });
  await beacon({ type: "time", vid: id1, delta: 30500 });
  await beacon({ type: "time", vid: id2, delta: 5000 }); // never opened
  await beacon({ type: "time", vid: id1, delta: -5 });
  await beacon({ type: "time", vid: id1, delta: 99 * 3600000 });
  assert.equal(kv.get(`bs:dur:${id1}`), "90500");
  assert.equal(kv.has(`bs:dur:${id2}`), false);
});

await test("bots, other sites and garbage aren't logged", async () => {
  const before = kv.get("bs:visits").size;
  await call(track, { method: "POST", headers: { "user-agent": "curl/8.4.0" }, body: JSON.stringify({ vid: id2 }) });
  await call(track, { method: "POST", headers: { "user-agent": V27E, origin: "https://evil.example" }, body: JSON.stringify({ vid: id2 }) });
  await call(track, { method: "POST", headers: { "user-agent": V27E }, body: "not json" });
  await call(track, { method: "POST", headers: { "user-agent": V27E }, body: JSON.stringify({ vid: "nope" }) });
  assert.equal(kv.get("bs:visits").size, before);
});

let cookie = "";
await test("/admin asks for the password and rejects a wrong one", async () => {
  const r = await call(admin, { url: "/admin" });
  assert.match(r.body, /type="password"/);
  assert.doesNotMatch(r.body, /103\.1\.2\.3/);
  const bad = await call(admin, { method: "POST", url: "/admin", headers: { "content-type": "application/x-www-form-urlencoded" }, body: "password=wrong" });
  assert.equal(bad.statusCode, 401);
  assert.match(bad.body, /Wrong password/);
});

await test("the right password logs in and shows the plays", async () => {
  const ok = await call(admin, { method: "POST", url: "/admin", headers: { "content-type": "application/x-www-form-urlencoded" }, body: "password=correct+horse+battery" });
  assert.equal(ok.statusCode, 303);
  cookie = ok.headers["set-cookie"].split(";")[0];
  assert.match(ok.headers["set-cookie"], /HttpOnly/);
  const r = await call(admin, { url: "/admin?range=7", headers: { cookie } });
  if (process.env.DUMP_ADMIN) (await import("node:fs")).writeFileSync(process.env.DUMP_ADMIN, r.body);
  for (const s of ["103.1.2.3", "Dhaka", "Bangladesh", "vivo V2237", "Chrome 131", "Android 14", "1m 31s", "Unique players"]) assert.ok(r.body.includes(s), s);
});

await test("the owner's own plays (logged in) aren't counted", async () => {
  const before = kv.get("bs:visits").size;
  await call(track, { method: "POST", headers: { "user-agent": WIN, cookie }, body: JSON.stringify({ vid: id2 }) });
  assert.equal(kv.get("bs:visits").size, before);
});

await test("values are HTML-escaped on the dashboard", async () => {
  await call(track, { method: "POST", headers: { "user-agent": WIN, "x-vercel-ip-city": "%3Cscript%3Ealert(1)%3C%2Fscript%3E" }, body: JSON.stringify({ vid: id2, referrer: "https://x.example/?q=<b>" }) });
  const r = await call(admin, { url: "/admin?range=1", headers: { cookie } });
  assert.doesNotMatch(r.body, /<script>alert/);
  assert.match(r.body, /&lt;script&gt;/);
});

await test("10 wrong passwords lock that IP out for a while", async () => {
  for (let i = 0; i < 10; i++) await call(admin, { method: "POST", headers: { "x-forwarded-for": "9.9.9.9" }, body: "password=nope" });
  const r = await call(admin, { method: "POST", headers: { "x-forwarded-for": "9.9.9.9" }, body: "password=correct+horse+battery" });
  assert.equal(r.statusCode, 429);
});

await test("log out clears the cookie", async () => {
  const r = await call(admin, { method: "POST", body: "action=logout", headers: { cookie } });
  assert.equal(r.statusCode, 303);
  assert.match(r.headers["set-cookie"], /Max-Age=0/);
});

server.close();
console.log(`RESULT: PASS (${passed} tests, ${TCP ? "REDIS_URL over TCP" : "Upstash REST"})`);
if (!TCP) {
  const { spawnSync } = await import("node:child_process");
  const { fileURLToPath } = await import("node:url");
  const env = { ...process.env };
  delete env.UPSTASH_REDIS_REST_URL;
  delete env.UPSTASH_REDIS_REST_TOKEN;
  const r = spawnSync(process.execPath, [fileURLToPath(import.meta.url), "--tcp"], { stdio: "inherit", env });
  process.exitCode = r.status ?? 1;
}
