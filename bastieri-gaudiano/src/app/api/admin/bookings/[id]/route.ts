import { z } from "zod";
import { get, upsert, list } from "@/lib/store";
import { getTreatments } from "@/lib/data";
import { ACTIVE_STATUSES, type Booking } from "@/lib/booking-shared";
import { audit } from "@/lib/security";
import { notifyStatus } from "@/lib/notify";
import { guard, json, fail } from "@/lib/api";

const schema = z.object({
  status: z.enum(["richiesta", "confermato", "spostamento_richiesto", "annullamento_richiesto", "annullato", "rifiutato", "completato"]),
  date: z.string().regex(/^\d{4}-\d{2}-\d{2}$/).optional(),
  time: z.string().regex(/^\d{2}:\d{2}$/).or(z.literal("")).optional(),
  staffNote: z.string().max(300).optional(),
  notifyPatient: z.boolean().default(true),
});

/** Cambio di stato da parte della segreteria (conferma, spostamento, annullamento…). */
export async function PATCH(req: Request, ctx: { params: Promise<{ id: string }> }) {
  const u = await guard("bookings", true);
  if (u instanceof Response) return u;
  const { id } = await ctx.params;
  const b = await get<Booking>("bookings", id);
  if (!b) return fail("Richiesta non trovata", 404);
  const parsed = schema.safeParse(await req.json().catch(() => ({})));
  if (!parsed.success) return fail("Dati non validi");
  const d = parsed.data;

  if (d.status === "confermato") {
    const date = d.date ?? b.date;
    const time = d.time ?? b.time;
    if (!time) return fail("Per confermare indica un orario.");
    const clash = (await list<Booking>("bookings")).find(
      (x) => x.id !== b.id && x.status === "confermato" && x.date === date && x.time === time,
    );
    if (clash) return fail(`Orario già occupato dall'appuntamento ${clash.code}.`, 409);
    b.date = date;
    b.time = time;
    b.mode = "slot";
    b.confirmedAt = new Date().toISOString();
  } else if (d.date) {
    b.date = d.date;
    if (d.time !== undefined) b.time = d.time;
  }
  const prev = b.status;
  b.status = d.status;
  if (d.staffNote !== undefined) b.staffNote = d.staffNote;
  b.history.push({ at: new Date().toISOString(), by: u.email, action: `Stato: ${prev} → ${d.status}`, note: d.staffNote });
  await upsert("bookings", b);
  await audit(u, "booking.status", b.code, `${prev} → ${d.status}`);
  if (d.notifyPatient) {
    const t = (await getTreatments()).find((x) => x.slug === b.treatment);
    await notifyStatus(b, t?.title ?? "Prima visita / controllo");
  }
  return json({ ok: true, item: b, active: ACTIVE_STATUSES.includes(b.status) });
}
