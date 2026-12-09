import { revalidatePath } from "next/cache";
import { list, replaceAll, type CollectionName } from "@/lib/store";
import { audit } from "@/lib/security";
import { guard, json, fail } from "@/lib/api";

export const dynamic = "force-dynamic";

const COLLECTIONS: CollectionName[] = [
  "settings", "treatments", "technologies", "posts", "team", "publications", "faq", "tour",
  "bookings", "messages", "media", "users", "audit",
];

/** Esporta tutti i dati in un file JSON (backup indipendente dalla piattaforma). */
export async function GET() {
  const u = await guard("backup");
  if (u instanceof Response) return u;
  const data: Record<string, unknown[]> = {};
  for (const c of COLLECTIONS) data[c] = await list(c);
  await audit(u, "backup.export", "all");
  const stamp = new Date().toISOString().replace(/[:.]/g, "-");
  return new Response(JSON.stringify({ format: "bg-backup", version: 1, createdAt: new Date().toISOString(), data }, null, 2), {
    headers: {
      "Content-Type": "application/json",
      "Content-Disposition": `attachment; filename="backup-bastieri-gaudiano-${stamp}.json"`,
      "Cache-Control": "no-store",
    },
  });
}

/** Ripristina da un backup. Le collezioni presenti nel file sostituiscono quelle attuali. */
export async function POST(req: Request) {
  const u = await guard("backup", true);
  if (u instanceof Response) return u;
  const body = (await req.json().catch(() => null)) as { format?: string; data?: Record<string, unknown[]> } | null;
  if (!body || body.format !== "bg-backup" || !body.data) return fail("File di backup non valido");
  const restored: string[] = [];
  for (const c of COLLECTIONS) {
    const docs = body.data[c];
    if (!Array.isArray(docs)) continue;
    if (!docs.every((d) => d && typeof d === "object" && typeof (d as { id?: unknown }).id === "string")) return fail(`Collezione ${c} non valida`);
    await replaceAll(c, docs as { id: string }[]);
    restored.push(c);
  }
  await audit(u, "backup.restore", restored.join(","));
  revalidatePath("/", "layout");
  return json({ ok: true, restored });
}
