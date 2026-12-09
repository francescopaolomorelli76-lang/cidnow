import { timingSafeEqual } from "node:crypto";
import { list } from "@/lib/store";
import { getTreatments } from "@/lib/data";
import type { Booking } from "@/lib/booking-shared";
import { SITE } from "@/lib/site";

export const dynamic = "force-dynamic";

/**
 * Feed iCalendar degli appuntamenti confermati, da sottoscrivere in Google Calendar,
 * Apple Calendar o Outlook: /api/calendar?key=CALENDAR_FEED_TOKEN
 * Per privacy il feed mostra solo iniziali del paziente e codice.
 */
export async function GET(req: Request) {
  const expected = process.env.CALENDAR_FEED_TOKEN || "";
  const key = new URL(req.url).searchParams.get("key") || "";
  const a = Buffer.from(key);
  const b = Buffer.from(expected);
  if (!expected || a.length !== b.length || !timingSafeEqual(a, b)) return new Response("Non autorizzato", { status: 401 });

  const [bookings, treatments] = await Promise.all([list<Booking>("bookings"), getTreatments()]);
  const titles = new Map(treatments.map((t) => [t.slug, t.title]));
  const esc = (s: string) => s.replace(/[\\;,]/g, (m) => "\\" + m).replace(/\n/g, "\\n");
  const stamp = new Date().toISOString().replace(/[-:]/g, "").slice(0, 15) + "Z";
  const events = bookings
    .filter((x) => x.status === "confermato" && x.time)
    .map((x) => {
      const start = `${x.date.replace(/-/g, "")}T${x.time.replace(":", "")}00`;
      const [h, m] = x.time.split(":").map(Number);
      const endMin = h * 60 + m + 30;
      const end = `${x.date.replace(/-/g, "")}T${String(Math.floor(endMin / 60)).padStart(2, "0")}${String(endMin % 60).padStart(2, "0")}00`;
      return [
        "BEGIN:VEVENT",
        `UID:${x.id}@bastieriegaudiano`,
        `DTSTAMP:${stamp}`,
        `DTSTART;TZID=Europe/Rome:${start}`,
        `DTEND;TZID=Europe/Rome:${end}`,
        `SUMMARY:${esc(`${x.code} · ${titles.get(x.treatment) ?? "Visita"} · ${x.firstName[0]}. ${x.lastName[0]}.`)}`,
        "END:VEVENT",
      ].join("\r\n");
    });
  const ics = ["BEGIN:VCALENDAR", "VERSION:2.0", `PRODID:-//${SITE.shortName}//Agenda//IT`, "CALSCALE:GREGORIAN", "X-WR-CALNAME:Appuntamenti confermati", ...events, "END:VCALENDAR"].join("\r\n");
  return new Response(ics, { headers: { "Content-Type": "text/calendar; charset=utf-8", "Cache-Control": "no-store" } });
}
