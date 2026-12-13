// Redis for the visitor log, with no packages. Works with either kind of
// database Vercel → Storage can connect to this project:
//   - Redis (REDIS_URL, redis:// or rediss://): spoken directly over TCP (RESP)
//   - Upstash (UPSTASH_REDIS_REST_URL/TOKEN or KV_REST_API_URL/TOKEN): its REST API
// Files under api/_lib are helpers, not endpoints (Vercel skips "_" paths).
const net = require("node:net");
const tls = require("node:tls");

function restConfig() {
  const url = process.env.UPSTASH_REDIS_REST_URL || process.env.KV_REST_API_URL;
  const token = process.env.UPSTASH_REDIS_REST_TOKEN || process.env.KV_REST_API_TOKEN;
  return url && token ? { url: url.replace(/\/$/, ""), token } : null;
}

function configured() {
  return restConfig() !== null || Boolean(process.env.REDIS_URL);
}

/** Runs commands in one round trip; returns each command's result (throws on errors). */
async function pipeline(commands) {
  if (commands.length === 0) return [];
  const cmds = commands.map((cmd) => cmd.map(String));
  const rest = restConfig();
  if (rest) return restPipeline(rest, cmds);
  if (process.env.REDIS_URL) return tcpPipeline(process.env.REDIS_URL, cmds);
  throw new Error("Redis is not configured");
}

async function restPipeline(c, cmds) {
  const res = await fetch(`${c.url}/pipeline`, {
    method: "POST",
    headers: { Authorization: `Bearer ${c.token}`, "Content-Type": "application/json" },
    body: JSON.stringify(cmds),
  });
  if (!res.ok) throw new Error(`Redis HTTP ${res.status}`);
  const out = await res.json();
  return out.map((r) => {
    if (r.error) throw new Error(r.error);
    return r.result;
  });
}

// --- RESP over TCP -------------------------------------------------------------

function encode(cmd) {
  let out = `*${cmd.length}\r\n`;
  for (const arg of cmd) out += `$${Buffer.byteLength(arg)}\r\n${arg}\r\n`;
  return out;
}

/** Parses one reply at `pos`: [value, nextPos], or null if more bytes are needed. */
function parse(buf, pos) {
  const end = buf.indexOf("\r\n", pos);
  if (end < 0) return null;
  const type = String.fromCharCode(buf[pos]);
  const line = buf.toString("utf8", pos + 1, end);
  const next = end + 2;
  if (type === "+") return [line, next];
  if (type === "-") return [new Error(line), next];
  if (type === ":") return [Number(line), next];
  if (type === "$") {
    const len = Number(line);
    if (len < 0) return [null, next];
    if (buf.length < next + len + 2) return null;
    return [buf.toString("utf8", next, next + len), next + len + 2];
  }
  if (type === "*") {
    const n = Number(line);
    if (n < 0) return [null, next];
    const arr = [];
    let p = next;
    for (let i = 0; i < n; i++) {
      const r = parse(buf, p);
      if (!r) return null;
      arr.push(r[0]);
      p = r[1];
    }
    return [arr, p];
  }
  throw new Error(`Unexpected Redis reply type ${type}`);
}

function tcpPipeline(redisUrl, cmds) {
  const u = new URL(redisUrl);
  const pre = [];
  if (u.password) pre.push(u.username ? ["AUTH", decodeURIComponent(u.username), decodeURIComponent(u.password)] : ["AUTH", decodeURIComponent(u.password)]);
  const db = u.pathname.replace("/", "");
  if (db && db !== "0") pre.push(["SELECT", db]);
  const all = [...pre, ...cmds];
  const port = Number(u.port) || 6379;
  return new Promise((resolve, reject) => {
    const sock = u.protocol === "rediss:" ? tls.connect({ host: u.hostname, port, servername: u.hostname }) : net.connect({ host: u.hostname, port });
    let buf = Buffer.alloc(0);
    const replies = [];
    let done = false;
    const finish = (err, value) => {
      if (done) return;
      done = true;
      sock.destroy();
      err ? reject(err) : resolve(value);
    };
    sock.setTimeout(8000, () => finish(new Error("Redis timeout")));
    sock.on("error", (err) => finish(err));
    sock.on(u.protocol === "rediss:" ? "secureConnect" : "connect", () => sock.write(all.map(encode).join("")));
    sock.on("data", (chunk) => {
      buf = Buffer.concat([buf, chunk]);
      let pos = 0;
      try {
        for (let r = parse(buf, pos); r; r = parse(buf, pos)) {
          replies.push(r[0]);
          pos = r[1];
          if (replies.length === all.length) break;
        }
      } catch (err) {
        return finish(err);
      }
      buf = buf.subarray(pos);
      if (replies.length === all.length) {
        const bad = replies.find((r) => r instanceof Error);
        return bad ? finish(bad) : finish(null, replies.slice(pre.length));
      }
    });
    sock.on("close", () => finish(new Error("Redis connection closed")));
  });
}

module.exports = { configured, pipeline };
