import { z } from "zod";
import { list, upsert } from "@/lib/store";
import { getTreatments } from "@/lib/data";
import type { Booking } from "@/lib/booking-shared";
import { clientIp, rateLimit, sameOrigin, audit } from "@/lib/security";
import { notifyStaffChange } from "@/lib/notify";
import { json, fail } from "@/lib/api";

async function find(token: string) {
  if (!token || token.length < 20) return null;
  return (await list<Booking>("bookings")).find((b) => b.token === token) ?? null;
}

function view(b: Booking, title: string) {
  return {
    code: b.code,
    treatment: title,
    mode: b.mode,
    date: b.date,
    time: b.time,
    band: b.band,
    status: b.status,
    firstName: b.firstName,
    staffNote: b.staffNote,
  };
}

export async function GET(_req: Request, ctx: { params: Promise<{ token: string }> }) {
  const ip = await clientIp();
  if (!rateLimit(`manage:${ip}`, 30, 10 * 60 * 1000)) return fail("Troppe richieste", 429);
  const { token } = await ctx.params;
  const b = await find(token);
  if (!b) return fail("Appuntamento non trovato", 404);
  const t = (await getTreatments()).find((x) => x.slug === b.treatment);
  return json(view(b, t?.title ?? "Prima visita / controllo"));
}

const patchSchema = z.object({
  action: z.enum(["cancel", "reschedule"]),
  message: z.string().trim().max(300).default(""),
});

export async function PATCH(req: Request, ctx: { params: Promise<{ token: string }> }) {
  if (!(await sameOrigin())) return fail("Origine non valida", 403);
  const ip = await clientIp();
  if (!rateLimit(`manage-w:${ip}`, 10, 60 * 60 * 1000)) return fail("Troppe richieste", 429);
  const { token } = await ctx.params;
  const b = await find(token);
  if (!b) return fail("Appuntamento non trovato", 404);
  const parsed = patchSchema.safeParse(await req.json().catch(() => ({})));
  if (!parsed.success) return fail("Richiesta non valida");
  if (["annullato", "rifiutato", "completato"].includes(b.status)) return fail("L'appuntamento non è più modificabile");

  const now = new Date().toISOString();
  const { action, message } = parsed.data;
  if (action === "cancel") {
    // Una richiesta non ancora confermata si annulla subito; un appuntamento confermato passa alla segreteria.
    b.status = b.status === "richiesta" ? "annullato" : "annullamento_richiesto";
    b.history.push({ at: now, by: "paziente", action: "Annullamento", note: message });
  } else {
    b.status = "spostamento_richiesto";
    b.history.push({ at: now, by: "paziente", action: "Richiesta di spostamento", note: message });
  }
  await upsert("bookings", b);
  await audit(null, `booking.${action}`, b.code);
  await notifyStaffChange(b, action === "cancel" ? "Annullamento" : "Richiesta di spostamento");
  const t = (await getTreatments()).find((x) => x.slug === b.treatment);
  return json(view(b, t?.title ?? "Prima visita / controllo"));
}
