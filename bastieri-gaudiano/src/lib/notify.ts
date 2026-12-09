import "server-only";
import { SITE } from "./site";
import { formatDateIt, STATUS_LABEL, type Booking } from "./booking-shared";

/**
 * Invio email transazionali tramite API HTTP compatibile Resend (nessun SDK).
 * Se RESEND_API_KEY non è impostata le email vengono solo registrate nel log del server:
 * nessun servizio a pagamento viene attivato senza autorizzazione.
 */
async function sendEmail(to: string, subject: string, text: string) {
  const key = process.env.RESEND_API_KEY;
  const from = process.env.EMAIL_FROM;
  if (!key || !from || !to) {
    console.info(`[email non inviata — servizio non configurato] a=${to} oggetto="${subject}"`);
    return { sent: false };
  }
  const res = await fetch("https://api.resend.com/emails", {
    method: "POST",
    headers: { Authorization: `Bearer ${key}`, "Content-Type": "application/json" },
    body: JSON.stringify({ from, to, subject, text }),
  });
  if (!res.ok) console.error("Invio email fallito", res.status, await res.text());
  return { sent: res.ok };
}

const manageUrl = (b: Booking) => `${SITE.url}/appuntamento/${b.token}`;

function when(b: Booking) {
  if (b.mode === "slot") return `${formatDateIt(b.date)} alle ${b.time}`;
  return `preferenza: ${formatDateIt(b.date)}${b.band && b.band !== "indifferente" ? `, ${b.band}` : ""}`;
}

const footer = `\n\n${SITE.name}\n${SITE.address.street}, ${SITE.address.postalCode} ${SITE.address.city}\nTel. ${SITE.phone}\n\nMessaggio automatico: non contiene informazioni cliniche.`;

export async function notifyNewRequest(b: Booking, treatmentTitle: string) {
  await sendEmail(
    b.email,
    `Richiesta ricevuta — codice ${b.code}`,
    `Gentile ${b.firstName},\n\nabbiamo ricevuto la sua richiesta di appuntamento per "${treatmentTitle}" (${when(b)}).\n\nATTENZIONE: questa NON è ancora una conferma. La segreteria la contatterà per confermare giorno e orario.\n\nPer modificare o annullare la richiesta: ${manageUrl(b)}${footer}`,
  );
  const staff = process.env.STAFF_NOTIFICATION_EMAIL;
  if (staff)
    await sendEmail(
      staff,
      `Nuova richiesta di appuntamento ${b.code}`,
      `Nuova richiesta dal sito.\nCodice: ${b.code}\nTrattamento: ${treatmentTitle}\nQuando: ${when(b)}\nPaziente: ${b.firstName} ${b.lastName}\nTelefono: ${b.phone}\n\nGestisci dal pannello: ${SITE.url}/admin`,
    );
}

export async function notifyStatus(b: Booking, treatmentTitle: string) {
  await sendEmail(
    b.email,
    `Aggiornamento appuntamento ${b.code}: ${STATUS_LABEL[b.status]}`,
    `Gentile ${b.firstName},\n\nlo stato della sua richiesta per "${treatmentTitle}" è ora: ${STATUS_LABEL[b.status]}.\nQuando: ${when(b)}${b.staffNote ? `\nNota della segreteria: ${b.staffNote}` : ""}\n\nGestisci l'appuntamento: ${manageUrl(b)}${footer}`,
  );
}

export async function notifyReminder(b: Booking, treatmentTitle: string) {
  return sendEmail(
    b.email,
    `Promemoria appuntamento ${b.code}`,
    `Gentile ${b.firstName},\n\nle ricordiamo l'appuntamento per "${treatmentTitle}" ${when(b)}.\nSe non può essere presente, la preghiamo di avvisarci: ${manageUrl(b)}${footer}`,
  );
}

export async function notifyStaffChange(b: Booking, action: string) {
  const staff = process.env.STAFF_NOTIFICATION_EMAIL;
  if (staff) await sendEmail(staff, `${action} — ${b.code}`, `Il paziente ${b.firstName} ${b.lastName} ha inviato: ${action}.\nGestisci dal pannello: ${SITE.url}/admin`);
}
