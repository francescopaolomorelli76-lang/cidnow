import { z } from "zod";
import { randomBytes } from "node:crypto";
import { list, upsert, newId } from "@/lib/store";
import { getSettings, getTreatments } from "@/lib/data";
import { availableSlots, ACTIVE_STATUSES, bookableDates, type Booking } from "@/lib/booking-shared";
import { clientIp, looksLikeBot, rateLimit, sameOrigin, audit } from "@/lib/security";
import { notifyNewRequest } from "@/lib/notify";
import { json, fail } from "@/lib/api";

const schema = z.object({
  treatment: z.string().min(1).max(80),
  date: z.string().regex(/^\d{4}-\d{2}-\d{2}$/),
  time: z.string().regex(/^(\d{2}:\d{2})?$/).default(""),
  band: z.enum(["", "mattina", "pomeriggio", "indifferente"]).default(""),
  firstName: z.string().trim().min(2).max(60),
  lastName: z.string().trim().min(2).max(60),
  phone: z.string().trim().regex(/^[+\d][\d\s./-]{5,19}$/, "Telefono non valido"),
  email: z.string().trim().email().max(120),
  notes: z.string().trim().max(300).default(""),
  privacy: z.literal(true),
  website: z.string().optional(),
  startedAt: z.union([z.number(), z.string()]).optional(),
});

const CODE_ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";
const makeCode = () =>
  "BG-" + Array.from(randomBytes(6), (b) => CODE_ALPHABET[b % CODE_ALPHABET.length]).join("");

export async function POST(req: Request) {
  if (!(await sameOrigin())) return fail("Origine non valida", 403);
  const ip = await clientIp();
  if (!rateLimit(`booking:${ip}`, 5, 60 * 60 * 1000)) return fail("Troppe richieste. Riprova più tardi o chiama lo studio.", 429);

  let body: unknown;
  try {
    body = await req.json();
  } catch {
    return fail("Richiesta non valida");
  }
  if (looksLikeBot(body as Record<string, unknown>)) return fail("Richiesta non valida");
  const parsed = schema.safeParse(body);
  if (!parsed.success) return fail("Controlla i campi evidenziati: " + parsed.error.issues.map((i) => i.path.join(".")).join(", "));
  const d = parsed.data;

  const [settings, treatments] = await Promise.all([getSettings(), getTreatments()]);
  const treatment = treatments.find((t) => t.slug === d.treatment) ?? (d.treatment === "prima-visita" ? { title: "Prima visita / controllo" } : null);
  if (!treatment) return fail("Trattamento non valido");
  if (!bookableDates(settings.availability).includes(d.date)) return fail("Data non disponibile");

  const av = settings.availability;
  let mode: Booking["mode"] = "preference";
  if (av.configured) {
    mode = "slot";
    const taken = (await list<Booking>("bookings")).filter((b) => ACTIVE_STATUSES.includes(b.status));
    if (!d.time || !availableSlots(av, d.date, taken).includes(d.time))
      return fail("L'orario scelto non è più disponibile. Seleziona un altro orario.", 409);
  }

  const now = new Date().toISOString();
  const booking: Booking = {
    id: newId("bk_"),
    code: makeCode(),
    token: randomBytes(24).toString("base64url"),
    treatment: d.treatment,
    mode,
    date: d.date,
    time: mode === "slot" ? d.time : "",
    band: mode === "preference" ? d.band || "indifferente" : "",
    firstName: d.firstName,
    lastName: d.lastName,
    phone: d.phone,
    email: d.email.toLowerCase(),
    notes: d.notes,
    status: "richiesta",
    staffNote: "",
    history: [{ at: now, by: "paziente", action: "Richiesta inviata dal sito" }],
    consent: { privacy: true, at: now, version: "2026-12" },
    createdAt: now,
  };
  await upsert("bookings", booking);
  await audit(null, "booking.create", booking.code);
  await notifyNewRequest(booking, treatment.title);

  return json({ ok: true, code: booking.code, token: booking.token, status: booking.status });
}
