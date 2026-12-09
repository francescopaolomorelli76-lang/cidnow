import "server-only";
import { headers } from "next/headers";
import { upsert, newId } from "./store";

const buckets = new Map<string, { n: number; reset: number }>();

/** Rate limit in memoria (per istanza). Con più istanze usare un archivio condiviso (es. tabella Supabase o Redis). */
export function rateLimit(key: string, max: number, windowMs: number) {
  const now = Date.now();
  const b = buckets.get(key);
  if (!b || b.reset < now) {
    buckets.set(key, { n: 1, reset: now + windowMs });
    return true;
  }
  b.n++;
  return b.n <= max;
}

export async function clientIp() {
  const h = await headers();
  return (h.get("x-forwarded-for")?.split(",")[0] || h.get("x-real-ip") || "local").trim();
}

/** Verifica che la richiesta provenga dal sito stesso (protezione CSRF per le API). */
export async function sameOrigin() {
  const h = await headers();
  const origin = h.get("origin");
  const host = h.get("x-forwarded-host") || h.get("host");
  // i browser moderni inviano sempre Origin o Sec-Fetch-Site sulle richieste POST/PATCH/DELETE;
  // senza nessuno dei due si tratta di un client non-browser, che non può usare i cookie della vittima
  const site = h.get("sec-fetch-site");
  if (site && site !== "same-origin" && site !== "none") return false;
  if (!origin) return true;
  try {
    return new URL(origin).host === host;
  } catch {
    return false;
  }
}

/** Anti-spam: campo esca vuoto e tempo minimo di compilazione. */
export function looksLikeBot(body: { website?: unknown; startedAt?: unknown }) {
  if (typeof body.website === "string" && body.website.trim() !== "") return true;
  const t = Number(body.startedAt);
  if (!Number.isFinite(t) || Date.now() - t < 2500) return true;
  return false;
}

export async function audit(user: { id: string; email: string } | null, action: string, target: string, details = "") {
  await upsert("audit", {
    id: newId("log_"),
    at: new Date().toISOString(),
    user: user?.email ?? "sistema",
    userId: user?.id ?? null,
    action,
    target,
    details: details.slice(0, 500),
    ip: await clientIp(),
  });
}
