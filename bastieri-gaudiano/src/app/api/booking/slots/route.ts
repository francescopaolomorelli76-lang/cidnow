import { list } from "@/lib/store";
import { getSettings } from "@/lib/data";
import { availableSlots, ACTIVE_STATUSES, type Booking } from "@/lib/booking-shared";
import { json, fail } from "@/lib/api";

export const dynamic = "force-dynamic";

/** Disponibilità effettive per una data: orari configurati dalla segreteria meno quelli già occupati. */
export async function GET(req: Request) {
  const date = new URL(req.url).searchParams.get("date") || "";
  if (!/^\d{4}-\d{2}-\d{2}$/.test(date)) return fail("Data non valida");
  const settings = await getSettings();
  if (!settings.availability.configured) return json({ configured: false, slots: [] });
  const taken = (await list<Booking>("bookings"))
    .filter((b) => ACTIVE_STATUSES.includes(b.status) && b.mode === "slot")
    .map((b) => ({ date: b.date, time: b.time }));
  return json({ configured: true, slots: availableSlots(settings.availability, date, taken) });
}
