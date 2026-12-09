import { z } from "zod";
import { upsert, newId } from "@/lib/store";
import { clientIp, looksLikeBot, rateLimit, sameOrigin, audit } from "@/lib/security";
import { json, fail } from "@/lib/api";

const schema = z.object({
  name: z.string().trim().min(2).max(80),
  email: z.string().trim().email().max(120),
  phone: z.string().trim().max(20).default(""),
  subject: z.string().trim().max(100).default(""),
  message: z.string().trim().min(5).max(1500),
  privacy: z.literal(true),
  website: z.string().optional(),
  startedAt: z.union([z.number(), z.string()]).optional(),
});

/** Modulo di contatto: solo messaggi testuali, nessun allegato o documentazione clinica. */
export async function POST(req: Request) {
  if (!(await sameOrigin())) return fail("Origine non valida", 403);
  const ip = await clientIp();
  if (!rateLimit(`contact:${ip}`, 5, 60 * 60 * 1000)) return fail("Troppe richieste. Riprova più tardi.", 429);
  const body = await req.json().catch(() => null);
  if (!body || looksLikeBot(body)) return fail("Richiesta non valida");
  const parsed = schema.safeParse(body);
  if (!parsed.success) return fail("Controlla i campi del modulo.");
  const { website: _w, startedAt: _s, ...data } = parsed.data;
  void _w;
  void _s;
  const id = newId("msg_");
  await upsert("messages", { id, ...data, read: false, createdAt: new Date().toISOString() });
  await audit(null, "message.create", id);
  return json({ ok: true });
}
