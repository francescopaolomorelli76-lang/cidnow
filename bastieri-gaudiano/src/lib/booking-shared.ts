/** Logica di prenotazione condivisa tra client e server (nessuna dipendenza server). */
import type { Availability } from "./content";

export type BookingStatus =
  | "richiesta"
  | "confermato"
  | "spostamento_richiesto"
  | "annullamento_richiesto"
  | "annullato"
  | "rifiutato"
  | "completato";

export const STATUS_LABEL: Record<BookingStatus, string> = {
  richiesta: "In attesa di conferma",
  confermato: "Confermato",
  spostamento_richiesto: "Spostamento richiesto",
  annullamento_richiesto: "Annullamento richiesto",
  annullato: "Annullato",
  rifiutato: "Non disponibile",
  completato: "Completato",
};

export type Booking = {
  id: string;
  code: string;
  token: string;
  treatment: string;
  mode: "slot" | "preference";
  date: string; // YYYY-MM-DD
  time: string; // HH:MM (slot) oppure ""
  band: "" | "mattina" | "pomeriggio" | "indifferente";
  firstName: string;
  lastName: string;
  phone: string;
  email: string;
  notes: string;
  status: BookingStatus;
  staffNote: string;
  history: { at: string; by: string; action: string; note?: string }[];
  consent: { privacy: boolean; at: string; version: string };
  createdAt: string;
  confirmedAt?: string;
  reminderSentAt?: string;
};

export const ACTIVE_STATUSES: BookingStatus[] = ["richiesta", "confermato", "spostamento_richiesto"];

/** Data e minuti correnti nel fuso orario di Roma. */
export function romeNow() {
  const parts = new Intl.DateTimeFormat("en-CA", {
    timeZone: "Europe/Rome",
    year: "numeric",
    month: "2-digit",
    day: "2-digit",
    hour: "2-digit",
    minute: "2-digit",
    hour12: false,
  }).formatToParts(new Date());
  const g = (t: string) => parts.find((p) => p.type === t)?.value ?? "00";
  return { date: `${g("year")}-${g("month")}-${g("day")}`, minutes: Number(g("hour")) * 60 + Number(g("minute")) };
}

export function addDays(date: string, n: number) {
  const [y, m, d] = date.split("-").map(Number);
  const dt = new Date(Date.UTC(y, m - 1, d + n));
  return dt.toISOString().slice(0, 10);
}

export function weekday(date: string) {
  const [y, m, d] = date.split("-").map(Number);
  return new Date(Date.UTC(y, m - 1, d)).getUTCDay();
}

const toMin = (t: string) => {
  const [h, m] = t.split(":").map(Number);
  return h * 60 + m;
};
const toHHMM = (m: number) => `${String(Math.floor(m / 60)).padStart(2, "0")}:${String(m % 60).padStart(2, "0")}`;

/** Intervalli "09:00-13:00,15:00-19:00" → orari di inizio slot. */
export function slotsForDay(av: Availability, date: string): string[] {
  if (!av.configured) return [];
  if (av.closures.includes(date)) return [];
  const spec = av.weekly[String(weekday(date))] || "";
  const out: string[] = [];
  for (const range of spec.split(",").map((s) => s.trim()).filter(Boolean)) {
    const [a, b] = range.split("-");
    if (!a || !b) continue;
    for (let m = toMin(a); m + av.slotMinutes <= toMin(b); m += av.slotMinutes) out.push(toHHMM(m));
  }
  return out;
}

export function availableSlots(av: Availability, date: string, taken: { date: string; time: string }[]) {
  const now = romeNow();
  const minNotice = av.minNoticeHours * 60;
  const takenSet = new Set(taken.filter((t) => t.date === date).map((t) => t.time));
  const daysDiff = (Date.parse(date) - Date.parse(now.date)) / 86400000;
  return slotsForDay(av, date).filter((t) => {
    if (takenSet.has(t)) return false;
    const minutesFromNow = daysDiff * 1440 + toMin(t) - now.minutes;
    return minutesFromNow >= minNotice;
  });
}

export function bookableDates(av: Availability) {
  const today = romeNow().date;
  const days: string[] = [];
  for (let i = 0; i <= (av.maxDaysAhead || 60); i++) days.push(addDays(today, i));
  return days;
}

export function formatDateIt(date: string) {
  if (!date) return "";
  const [y, m, d] = date.split("-").map(Number);
  return new Intl.DateTimeFormat("it-IT", { weekday: "long", day: "numeric", month: "long", year: "numeric", timeZone: "UTC" }).format(
    new Date(Date.UTC(y, m - 1, d)),
  );
}
