// Upstash Redis over its REST API (no packages needed). Vercel → Storage →
// Upstash Redis, connected to this project, sets the URL and token env vars.
// Files under api/_lib are helpers, not endpoints (Vercel skips "_" paths).

function config() {
  const url = process.env.UPSTASH_REDIS_REST_URL || process.env.KV_REST_API_URL;
  const token = process.env.UPSTASH_REDIS_REST_TOKEN || process.env.KV_REST_API_TOKEN;
  return url && token ? { url: url.replace(/\/$/, ""), token } : null;
}

function configured() {
  return config() !== null;
}

/** Runs commands in one round trip; returns each command's result (throws on errors). */
async function pipeline(commands) {
  const c = config();
  if (!c) throw new Error("Redis is not configured");
  if (commands.length === 0) return [];
  const res = await fetch(`${c.url}/pipeline`, {
    method: "POST",
    headers: { Authorization: `Bearer ${c.token}`, "Content-Type": "application/json" },
    body: JSON.stringify(commands.map((cmd) => cmd.map(String))),
  });
  if (!res.ok) throw new Error(`Redis HTTP ${res.status}`);
  const out = await res.json();
  return out.map((r) => {
    if (r.error) throw new Error(r.error);
    return r.result;
  });
}

module.exports = { configured, pipeline };
