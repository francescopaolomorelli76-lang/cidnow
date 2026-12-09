import { list, upsert } from "@/lib/store";
import { getTreatments } from "@/lib/data";
import { addDays, romeNow, type Booking } from "@/lib/booking-shared";
import { notifyReminder } from "@/lib/notify";

export const dynamic = "force-dynamic";

/**
 * Promemoria del giorno prima per gli appuntamenti confermati.
 * Da invocare una volta al giorno (es. Vercel Cron) con header Authorization: Bearer CRON_SECRET.
 */
export async function GET(req: Request) {
  const secret = process.env.CRON_SECRET;
  if (!secret || req.headers.get("authorization") !== `Bearer ${secret}`) return new Response("Non autorizzato", { status: 401 });
  const tomorrow = addDays(romeNow().date, 1);
  const titles = new Map((await getTreatments()).map((t) => [t.slug, t.title]));
  const due = (await list<Booking>("bookings")).filter((b) => b.status === "confermato" && b.date === tomorrow && !b.reminderSentAt);
  let sent = 0;
  for (const b of due) {
    const r = await notifyReminder(b, titles.get(b.treatment) ?? "Visita");
    if (r.sent) {
      b.reminderSentAt = new Date().toISOString();
      b.history.push({ at: b.reminderSentAt, by: "sistema", action: "Promemoria inviato" });
      await upsert("bookings", b);
      sent++;
    }
  }
  return Response.json({ date: tomorrow, due: due.length, sent });
}
