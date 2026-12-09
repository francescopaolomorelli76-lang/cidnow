import { z } from "zod";
import { list } from "@/lib/store";
import { ensureBootstrapAdmin, setSession, verifyPassword, publicUser, type AdminUser } from "@/lib/auth";
import { clientIp, rateLimit, sameOrigin, audit } from "@/lib/security";
import { json, fail } from "@/lib/api";

const schema = z.object({ email: z.string().email(), password: z.string().min(1).max(200) });

export async function POST(req: Request) {
  if (!(await sameOrigin())) return fail("Origine non valida", 403);
  const ip = await clientIp();
  if (!rateLimit(`login:${ip}`, 8, 15 * 60 * 1000)) return fail("Troppi tentativi. Riprova tra 15 minuti.", 429);
  if (!process.env.SESSION_SECRET || process.env.SESSION_SECRET.length < 32)
    return fail("Pannello non configurato: impostare SESSION_SECRET (vedi .env.example).", 503);

  await ensureBootstrapAdmin();
  const parsed = schema.safeParse(await req.json().catch(() => ({})));
  if (!parsed.success) return fail("Credenziali non valide", 401);
  // limite anche per account, contro tentativi distribuiti su più IP
  if (!rateLimit(`login-email:${parsed.data.email.toLowerCase()}`, 10, 15 * 60 * 1000)) return fail("Troppi tentativi. Riprova tra 15 minuti.", 429);
  const users = await list<AdminUser>("users");
  const user = users.find((u) => u.email === parsed.data.email.toLowerCase() && u.active);
  // verifica sempre un hash per non rivelare l'esistenza dell'account tramite i tempi di risposta
  const ok = await verifyPassword(parsed.data.password, user?.passwordHash ?? "scrypt:00:00");
  if (!user || !ok) {
    await audit(null, "auth.failed", parsed.data.email.toLowerCase());
    await new Promise((r) => setTimeout(r, 600)); // rallenta i tentativi automatici
    return fail("Credenziali non valide", 401);
  }
  await setSession(user.id);
  await audit(user, "auth.login", user.email);
  return json({ ok: true, user: publicUser(user) });
}
