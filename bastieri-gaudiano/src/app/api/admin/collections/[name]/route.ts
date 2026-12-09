import { revalidatePath } from "next/cache";
import { list, upsert, remove, get, newId, type CollectionName } from "@/lib/store";
import { can, type Permission } from "@/lib/auth";
import { audit } from "@/lib/security";
import { guard, json, fail } from "@/lib/api";
import { DEFAULT_SETTINGS } from "@/lib/content";

/** Collezioni modificabili dal pannello e relativo permesso. */
const MAP: Partial<Record<CollectionName, Permission>> = {
  treatments: "treatments",
  technologies: "treatments",
  posts: "posts",
  team: "team",
  publications: "publications",
  faq: "faq",
  tour: "tour",
  settings: "settings",
  bookings: "bookings",
  messages: "messages",
  audit: "audit",
  media: "media",
};

const READ_ONLY: CollectionName[] = ["audit"];
// la segreteria può aggiornare solo questi campi delle impostazioni
const SECRETARY_SETTINGS = ["hours", "hoursNote", "availability", "announcement", "announcementActive"];

export const dynamic = "force-dynamic";

function resolve(name: string): { c: CollectionName; p: Permission } | null {
  const p = MAP[name as CollectionName];
  return p ? { c: name as CollectionName, p } : null;
}

export async function GET(_req: Request, ctx: { params: Promise<{ name: string }> }) {
  const r = resolve((await ctx.params).name);
  if (!r) return fail("Collezione sconosciuta", 404);
  // le impostazioni sono leggibili da chi gestisce orari o comunicazioni
  const perm: Permission = r.c === "settings" ? "hours" : r.p;
  const u = await guard(perm);
  if (u instanceof Response) {
    if (r.c === "settings") {
      const u2 = await guard("settings");
      if (u2 instanceof Response) return u2;
    } else return u;
  }
  let items = await list(r.c);
  if (r.c === "settings" && items.length === 0) items = [DEFAULT_SETTINGS];
  if (r.c === "audit") items = items.slice(0, 1000);
  return json({ items });
}

export async function POST(req: Request, ctx: { params: Promise<{ name: string }> }) {
  const r = resolve((await ctx.params).name);
  if (!r || READ_ONLY.includes(r.c)) return fail("Operazione non consentita", 403);
  const isSettings = r.c === "settings";
  const u = await guard(isSettings ? "hours" : r.p, true);
  if (u instanceof Response) return u;
  const doc = (await req.json().catch(() => null)) as Record<string, unknown> | null;
  if (!doc || typeof doc !== "object") return fail("Documento non valido");
  if (JSON.stringify(doc).length > 200_000) return fail("Documento troppo grande");

  if (isSettings) {
    const current = ((await get("settings", "settings")) as Record<string, unknown>) || { ...DEFAULT_SETTINGS };
    const allowed = can(u.role, "settings") ? Object.keys(doc) : SECRETARY_SETTINGS;
    const next: Record<string, unknown> = { ...DEFAULT_SETTINGS, ...current, id: "settings" };
    for (const k of allowed) if (k in doc && k !== "id") next[k] = doc[k];
    await upsert("settings", next as { id: string });
    await audit(u, "settings.update", "settings", Object.keys(doc).filter((k) => allowed.includes(k)).join(","));
  } else {
    const id = typeof doc.id === "string" && doc.id ? doc.id : newId();
    await upsert(r.c, { ...doc, id });
    await audit(u, `${r.c}.save`, id, typeof doc.title === "string" ? doc.title : typeof doc.name === "string" ? doc.name : "");
    doc.id = id;
  }
  revalidatePath("/", "layout");
  return json({ ok: true, item: doc });
}

export async function DELETE(req: Request, ctx: { params: Promise<{ name: string }> }) {
  const r = resolve((await ctx.params).name);
  if (!r || READ_ONLY.includes(r.c) || r.c === "settings") return fail("Operazione non consentita", 403);
  const u = await guard(r.p, true);
  if (u instanceof Response) return u;
  const id = new URL(req.url).searchParams.get("id");
  if (!id) return fail("id mancante");
  await remove(r.c, id);
  await audit(u, `${r.c}.delete`, id);
  revalidatePath("/", "layout");
  return json({ ok: true });
}
