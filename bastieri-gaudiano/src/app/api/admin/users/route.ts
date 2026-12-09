import { z } from "zod";
import { list, upsert, remove } from "@/lib/store";
import { hashPassword, publicUser, type AdminUser } from "@/lib/auth";
import { audit } from "@/lib/security";
import { guard, json, fail } from "@/lib/api";

export const dynamic = "force-dynamic";

export async function GET() {
  const u = await guard("users");
  if (u instanceof Response) return u;
  return json({ items: (await list<AdminUser>("users")).map(publicUser) });
}

const schema = z.object({
  id: z.string().optional(),
  email: z.string().email(),
  name: z.string().min(2).max(80),
  role: z.enum(["admin", "segreteria", "editor"]),
  active: z.boolean().default(true),
  password: z.string().min(12, "La password deve avere almeno 12 caratteri").max(200).optional().or(z.literal("")),
});

export async function POST(req: Request) {
  const u = await guard("users", true);
  if (u instanceof Response) return u;
  const parsed = schema.safeParse(await req.json().catch(() => ({})));
  if (!parsed.success) return fail(parsed.error.issues[0]?.message ?? "Dati non validi");
  const d = parsed.data;
  const users = await list<AdminUser>("users");
  const existing = d.id ? users.find((x) => x.id === d.id) : undefined;
  if (users.some((x) => x.email === d.email.toLowerCase() && x.id !== d.id)) return fail("Email già in uso");
  if (!existing && !d.password) return fail("Imposta una password per il nuovo utente");
  if (existing && existing.id === u.id && (d.role !== "admin" || !d.active)) return fail("Non puoi ridurre i tuoi permessi");
  const doc: AdminUser = {
    id: existing?.id ?? crypto.randomUUID(),
    email: d.email.toLowerCase(),
    name: d.name,
    role: d.role,
    active: d.active,
    passwordHash: d.password ? await hashPassword(d.password) : existing!.passwordHash,
    createdAt: existing?.createdAt ?? new Date().toISOString(),
  };
  await upsert("users", doc);
  await audit(u, existing ? "users.update" : "users.create", doc.email, `ruolo=${doc.role}${d.password ? " password aggiornata" : ""}`);
  return json({ ok: true, item: publicUser(doc) });
}

export async function DELETE(req: Request) {
  const u = await guard("users", true);
  if (u instanceof Response) return u;
  const id = new URL(req.url).searchParams.get("id");
  if (!id || id === u.id) return fail("Operazione non consentita");
  await remove("users", id);
  await audit(u, "users.delete", id);
  return json({ ok: true });
}
