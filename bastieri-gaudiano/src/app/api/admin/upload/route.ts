import { promises as fs } from "node:fs";
import path from "node:path";
import { upsert, newId } from "@/lib/store";
import { audit } from "@/lib/security";
import { guard, json, fail } from "@/lib/api";

const ALLOWED: Record<string, string> = {
  "image/jpeg": "jpg",
  "image/png": "png",
  "image/webp": "webp",
  "image/avif": "avif",
  "video/mp4": "mp4",
  "video/webm": "webm",
  "model/gltf-binary": "glb",
  "application/octet-stream": "glb",
};
const MAX = 60 * 1024 * 1024;

/**
 * Caricamento di foto, video della homepage e modelli 3D.
 * Con Supabase configurato i file vanno nello Storage (bucket pubblico SUPABASE_BUCKET);
 * altrimenti in /public/uploads (solo per server con disco persistente).
 */
export async function POST(req: Request) {
  const u = await guard("media", true);
  if (u instanceof Response) return u;
  const form = await req.formData().catch(() => null);
  const file = form?.get("file");
  if (!(file instanceof File)) return fail("Nessun file");
  if (file.size > MAX) return fail("File troppo grande (max 60 MB)");
  let ext = ALLOWED[file.type];
  if (file.type === "application/octet-stream" && !file.name.toLowerCase().endsWith(".glb")) ext = "";
  if (!ext) return fail("Formato non consentito");
  const alt = String(form?.get("alt") || "").slice(0, 200);
  const id = newId("m_");
  const name = `${id}.${ext}`;
  const buf = Buffer.from(await file.arrayBuffer());
  let url = "";
  const SUPA = process.env.SUPABASE_URL;
  const KEY = process.env.SUPABASE_SERVICE_ROLE_KEY;
  const BUCKET = process.env.SUPABASE_BUCKET || "media";
  if (SUPA && KEY) {
    const res = await fetch(`${SUPA}/storage/v1/object/${BUCKET}/${name}`, {
      method: "POST",
      headers: { Authorization: `Bearer ${KEY}`, apikey: KEY, "Content-Type": file.type, "x-upsert": "false" },
      body: buf,
    });
    if (!res.ok) return fail("Caricamento non riuscito", 502);
    url = `${SUPA}/storage/v1/object/public/${BUCKET}/${name}`;
  } else {
    const dir = path.join(process.cwd(), "public", "uploads");
    await fs.mkdir(dir, { recursive: true });
    await fs.writeFile(path.join(dir, name), buf);
    url = `/uploads/${name}`;
  }
  const doc = { id, url, type: file.type, size: file.size, originalName: file.name.slice(0, 120), alt, createdAt: new Date().toISOString() };
  await upsert("media", doc);
  await audit(u, "media.upload", id, file.name);
  return json({ ok: true, item: doc });
}
