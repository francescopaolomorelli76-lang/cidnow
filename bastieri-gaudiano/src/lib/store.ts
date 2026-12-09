import "server-only";
import { promises as fs } from "node:fs";
import path from "node:path";
import { DEFAULT_TREATMENTS } from "./treatments";
import { DEFAULT_POSTS } from "./posts";
import { DEFAULT_FAQ, DEFAULT_PUBLICATIONS, DEFAULT_SETTINGS, DEFAULT_TEAM, DEFAULT_TECHNOLOGIES, DEFAULT_TOUR } from "./content";

/**
 * Store documentale minimale con due adattatori:
 *  - Supabase (PostgREST via fetch, nessun SDK) se SUPABASE_URL e SUPABASE_SERVICE_ROLE_KEY sono impostati
 *  - file JSON in ./data (sviluppo locale e server con disco persistente)
 * Ogni documento appartiene a una "collezione" e ha un `id`.
 * Tabella SQL: vedi supabase/schema.sql
 */

export type CollectionName =
  | "treatments"
  | "posts"
  | "team"
  | "publications"
  | "faq"
  | "technologies"
  | "tour"
  | "settings"
  | "bookings"
  | "messages"
  | "users"
  | "audit"
  | "media";

const SEEDS: Partial<Record<CollectionName, { id: string }[]>> = {
  treatments: DEFAULT_TREATMENTS,
  posts: DEFAULT_POSTS,
  team: DEFAULT_TEAM,
  publications: DEFAULT_PUBLICATIONS,
  faq: DEFAULT_FAQ,
  technologies: DEFAULT_TECHNOLOGIES,
  tour: DEFAULT_TOUR,
  settings: [DEFAULT_SETTINGS],
};

const SUPA_URL = process.env.SUPABASE_URL;
const SUPA_KEY = process.env.SUPABASE_SERVICE_ROLE_KEY;
const useSupabase = Boolean(SUPA_URL && SUPA_KEY);
const DATA_DIR = process.env.DATA_DIR || path.join(process.cwd(), "data");

// ---------- adattatore file ----------
const locks = new Map<string, Promise<unknown>>();
async function withLock<T>(key: string, fn: () => Promise<T>): Promise<T> {
  const prev = locks.get(key) ?? Promise.resolve();
  const next = prev.then(fn, fn);
  locks.set(key, next.catch(() => undefined));
  return next;
}

async function fileRead(c: CollectionName): Promise<Record<string, unknown>[]> {
  try {
    const raw = await fs.readFile(path.join(DATA_DIR, `${c}.json`), "utf8");
    return JSON.parse(raw);
  } catch {
    return (SEEDS[c] as Record<string, unknown>[] | undefined)?.map((d) => ({ ...d })) ?? [];
  }
}
async function fileWrite(c: CollectionName, docs: Record<string, unknown>[]) {
  await fs.mkdir(DATA_DIR, { recursive: true });
  const tmp = path.join(DATA_DIR, `${c}.json.tmp`);
  await fs.writeFile(tmp, JSON.stringify(docs, null, 2), "utf8");
  await fs.rename(tmp, path.join(DATA_DIR, `${c}.json`));
}

// ---------- adattatore Supabase ----------
async function supa(pathAndQuery: string, init: RequestInit = {}) {
  const res = await fetch(`${SUPA_URL}/rest/v1/${pathAndQuery}`, {
    ...init,
    headers: {
      apikey: SUPA_KEY!,
      Authorization: `Bearer ${SUPA_KEY}`,
      "Content-Type": "application/json",
      Prefer: "return=representation,resolution=merge-duplicates",
      ...(init.headers || {}),
    },
    cache: "no-store",
  });
  if (!res.ok) throw new Error(`Supabase ${res.status}: ${await res.text()}`);
  const t = await res.text();
  return t ? JSON.parse(t) : null;
}

async function supaList(c: CollectionName): Promise<Record<string, unknown>[]> {
  const rows: { id: string; data: Record<string, unknown> }[] = await supa(
    `documents?collection=eq.${c}&select=id,data&order=updated_at.desc`,
  );
  if (rows.length === 0 && SEEDS[c]) return (SEEDS[c] as Record<string, unknown>[]).map((d) => ({ ...d }));
  return rows.map((r) => ({ ...r.data, id: r.id }));
}

// ---------- API pubblica ----------
export async function list<T = Record<string, unknown>>(c: CollectionName): Promise<T[]> {
  return (useSupabase ? await supaList(c) : await fileRead(c)) as T[];
}

export async function get<T = Record<string, unknown>>(c: CollectionName, id: string): Promise<T | null> {
  const all = await list<{ id: string }>(c);
  return (all.find((d) => d.id === id) as T) ?? null;
}

export async function upsert<T extends { id: string }>(c: CollectionName, doc: T): Promise<T> {
  if (useSupabase) {
    // al primo salvataggio di una collezione con seed, materializza i seed
    const existing: unknown[] = await supa(`documents?collection=eq.${c}&select=id&limit=1`);
    if (existing.length === 0 && SEEDS[c]) {
      await supa("documents", {
        method: "POST",
        body: JSON.stringify(SEEDS[c]!.map((d) => ({ collection: c, id: d.id, data: d }))),
      });
    }
    await supa("documents", {
      method: "POST",
      body: JSON.stringify({ collection: c, id: doc.id, data: doc, updated_at: new Date().toISOString() }),
    });
    return doc;
  }
  return withLock(c, async () => {
    const all = await fileRead(c);
    const i = all.findIndex((d) => d.id === doc.id);
    if (i >= 0) all[i] = doc as unknown as Record<string, unknown>;
    else all.unshift(doc as unknown as Record<string, unknown>);
    await fileWrite(c, all);
    return doc;
  });
}

export async function remove(c: CollectionName, id: string): Promise<void> {
  if (useSupabase) {
    const existing: unknown[] = await supa(`documents?collection=eq.${c}&select=id&limit=1`);
    if (existing.length === 0 && SEEDS[c]) {
      await supa("documents", {
        method: "POST",
        body: JSON.stringify(SEEDS[c]!.filter((d) => d.id !== id).map((d) => ({ collection: c, id: d.id, data: d }))),
      });
      return;
    }
    await supa(`documents?collection=eq.${c}&id=eq.${encodeURIComponent(id)}`, { method: "DELETE" });
    return;
  }
  await withLock(c, async () => {
    const all = await fileRead(c);
    await fileWrite(c, all.filter((d) => d.id !== id));
  });
}

export async function replaceAll(c: CollectionName, docs: { id: string }[]): Promise<void> {
  if (useSupabase) {
    await supa(`documents?collection=eq.${c}`, { method: "DELETE" });
    if (docs.length)
      await supa("documents", { method: "POST", body: JSON.stringify(docs.map((d) => ({ collection: c, id: d.id, data: d }))) });
    return;
  }
  await withLock(c, () => fileWrite(c, docs as Record<string, unknown>[]));
}

export const storeKind = useSupabase ? "supabase" : "file";

export function newId(prefix = "") {
  return prefix + crypto.randomUUID().replace(/-/g, "").slice(0, 16);
}
