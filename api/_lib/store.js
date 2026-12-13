// Visit storage. Game traffic is small, so everything lives in one sorted set
// and the dashboard computes its numbers from the visits themselves.
//   bs:visits          sorted set of visit JSON, scored by time, kept 90 days
//   bs:dur:<view id>   active play time (ms) of that game open, expires with it
//   bs:login:<ip>      failed-login counter (15 minutes)
const { pipeline } = require("./redis");

const RETAIN_MS = 90 * 86400000;
const RETAIN_S = RETAIN_MS / 1000;
const MAX_LOADED = 5000;

async function recordVisit(visit) {
  await pipeline([
    ["ZADD", "bs:visits", visit.ts, JSON.stringify(visit)],
    ["ZREMRANGEBYSCORE", "bs:visits", 0, visit.ts - RETAIN_MS],
    ["SET", `bs:dur:${visit.id}`, 0, "EX", RETAIN_S, "NX"],
  ]);
}

/** Adds play time to a known game open; unknown ids are ignored. */
async function recordTime(id, deltaMs) {
  const [exists] = await pipeline([["EXISTS", `bs:dur:${id}`]]);
  if (Number(exists) !== 1) return;
  await pipeline([["INCRBY", `bs:dur:${id}`, deltaMs]]);
}

/** Visits from the last `days` days, newest first, each with durationMs (null = not reported). */
async function loadVisits(days, now = Date.now()) {
  const [raw] = await pipeline([["ZRANGE", "bs:visits", "+inf", now - days * 86400000, "BYSCORE", "REV", "LIMIT", 0, MAX_LOADED]]);
  const visits = [];
  for (const m of raw || []) {
    try {
      const v = JSON.parse(m);
      if (v && v.ts) visits.push(v);
    } catch {}
  }
  if (visits.length) {
    const [durs] = await pipeline([["MGET", ...visits.map((v) => `bs:dur:${v.id}`)]]);
    visits.forEach((v, i) => {
      const ms = durs && durs[i] != null ? Number(durs[i]) : null;
      v.durationMs = ms && ms > 0 ? ms : null;
    });
  }
  return visits;
}

async function loginBlocked(ip) {
  const [n] = await pipeline([["GET", `bs:login:${ip}`]]);
  return Number(n || 0) >= 10;
}

async function noteFailedLogin(ip) {
  await pipeline([["INCR", `bs:login:${ip}`], ["EXPIRE", `bs:login:${ip}`, 900]]);
}

module.exports = { recordVisit, recordTime, loadVisits, loginBlocked, noteFailedLogin, MAX_LOADED };
