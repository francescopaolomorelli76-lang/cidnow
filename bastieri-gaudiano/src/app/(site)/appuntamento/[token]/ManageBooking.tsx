"use client";
import { useEffect, useState } from "react";
import { formatDateIt, STATUS_LABEL, type BookingStatus } from "@/lib/booking-shared";
import { postJson, STATIC_PREVIEW } from "@/components/forms";
import { SITE } from "@/lib/site";

type View = { code: string; treatment: string; mode: "slot" | "preference"; date: string; time: string; band: string; status: BookingStatus; firstName: string; staffNote: string };

export default function ManageBooking({ token }: { token: string }) {
  const [b, setB] = useState<View | null>(null);
  const [err, setErr] = useState("");
  const [msg, setMsg] = useState("");
  const [busy, setBusy] = useState(false);
  const [confirm, setConfirm] = useState<"" | "cancel" | "reschedule">("");

  useEffect(() => {
    if (STATIC_PREVIEW) return setErr("Anteprima statica: la gestione degli appuntamenti è attiva nel sito pubblicato.");
    fetch(`/api/booking/${encodeURIComponent(token)}`)
      .then(async (r) => (r.ok ? setB(await r.json()) : setErr("Appuntamento non trovato. Verifica il link ricevuto via email o contatta lo studio.")))
      .catch(() => setErr("Connessione non disponibile."));
  }, [token]);

  async function act(action: "cancel" | "reschedule") {
    setBusy(true);
    const r = await postJson<View>(`/api/booking/${encodeURIComponent(token)}`, { action, message: msg }, "PATCH");
    setBusy(false);
    setConfirm("");
    if (r.ok) setB(r.data);
    else setErr(r.error);
  }

  if (err)
    return (
      <div className="card" style={{ padding: 28, display: "grid", gap: 12 }}>
        <p>{err}</p>
        <a className="btn btn-navy" href={`tel:${SITE.phoneE164}`} style={{ justifySelf: "start" }}>
          Chiama {SITE.phone}
        </a>
      </div>
    );
  if (!b) return <div className="card" style={{ height: 240 }} aria-busy="true" />;
  const closed = ["annullato", "rifiutato", "completato"].includes(b.status);
  return (
    <div className="card" style={{ padding: "clamp(22px,4vw,36px)", display: "grid", gap: 18 }}>
      <div style={{ display: "flex", justifyContent: "space-between", flexWrap: "wrap", gap: 10, alignItems: "center" }}>
        <h2 style={{ fontSize: "1.4rem" }}>Ciao {b.firstName}</h2>
        <span className={`status status-${b.status}`}>{STATUS_LABEL[b.status]}</span>
      </div>
      <div className="summary">
        <dl>
          <dt>Codice</dt>
          <dd>{b.code}</dd>
          <dt>Trattamento</dt>
          <dd>{b.treatment}</dd>
          <dt>{b.mode === "slot" ? "Data e ora" : "Preferenza"}</dt>
          <dd>
            {formatDateIt(b.date)}
            {b.mode === "slot" ? ` alle ${b.time}` : b.band ? `, ${b.band}` : ""}
          </dd>
          {b.staffNote && (
            <>
              <dt>Nota dello studio</dt>
              <dd style={{ fontWeight: 500 }}>{b.staffNote}</dd>
            </>
          )}
        </dl>
      </div>
      {b.status === "richiesta" && <p className="notice">La richiesta è in attesa di conferma da parte della segreteria.</p>}
      {!closed && (
        <div style={{ display: "grid", gap: 12 }}>
          <div className="field">
            <label htmlFor="m-msg">Messaggio per la segreteria (facoltativo)</label>
            <textarea id="m-msg" className="textarea" maxLength={300} value={msg} onChange={(e) => setMsg(e.target.value)} placeholder="Es. disponibilità alternative" />
          </div>
          {confirm ? (
            <div className="alert alert-error" style={{ display: "grid", gap: 10 }}>
              <span>{confirm === "cancel" ? "Confermi di voler annullare?" : "Confermi la richiesta di spostamento?"}</span>
              <div style={{ display: "flex", gap: 8 }}>
                <button className="btn btn-navy btn-sm" disabled={busy} onClick={() => act(confirm)}>
                  Sì, conferma
                </button>
                <button className="btn btn-ghost btn-sm" onClick={() => setConfirm("")}>
                  No
                </button>
              </div>
            </div>
          ) : (
            <div style={{ display: "flex", flexWrap: "wrap", gap: 10 }}>
              <button className="btn btn-navy" onClick={() => setConfirm("reschedule")}>
                Chiedi di spostare
              </button>
              <button className="btn btn-ghost" onClick={() => setConfirm("cancel")}>
                Annulla appuntamento
              </button>
            </div>
          )}
        </div>
      )}
    </div>
  );
}
