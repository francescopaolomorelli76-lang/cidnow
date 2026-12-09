"use client";
import Link from "next/link";
import { useRef, useState } from "react";
import { postJson } from "./forms";

export default function ContactForm() {
  const started = useRef(Date.now());
  const [state, setState] = useState<{ status: "idle" | "sending" | "ok" | "error"; msg?: string }>({ status: "idle" });
  async function onSubmit(e: React.FormEvent<HTMLFormElement>) {
    e.preventDefault();
    const form = e.currentTarget;
    const f = new FormData(form);
    setState({ status: "sending" });
    const r = await postJson("/api/contact", {
      name: f.get("name"),
      email: f.get("email"),
      phone: f.get("phone"),
      subject: f.get("subject"),
      message: f.get("message"),
      privacy: f.get("privacy") === "on",
      website: f.get("website"),
      startedAt: started.current,
    });
    if (r.ok) {
      setState({ status: "ok" });
      form.reset();
    } else setState({ status: "error", msg: r.error });
  }
  if (state.status === "ok")
    return (
      <div className="alert alert-ok" role="status">
        Grazie, il tuo messaggio è stato inviato. La segreteria ti risponderà al più presto.
      </div>
    );
  return (
    <form className="form" onSubmit={onSubmit} noValidate={false} id="modulo">
      <div className="form-row">
        <div className="field">
          <label htmlFor="c-name">Nome e cognome</label>
          <input id="c-name" name="name" className="input" required minLength={2} maxLength={80} autoComplete="name" />
        </div>
        <div className="field">
          <label htmlFor="c-email">Email</label>
          <input id="c-email" name="email" type="email" className="input" required maxLength={120} autoComplete="email" />
        </div>
      </div>
      <div className="form-row">
        <div className="field">
          <label htmlFor="c-phone">Telefono (facoltativo)</label>
          <input id="c-phone" name="phone" type="tel" className="input" maxLength={20} autoComplete="tel" />
        </div>
        <div className="field">
          <label htmlFor="c-subject">Oggetto</label>
          <select id="c-subject" name="subject" className="select">
            <option>Informazioni generali</option>
            <option>Informazioni su un trattamento</option>
            <option>Appuntamenti</option>
            <option>Amministrazione</option>
          </select>
        </div>
      </div>
      <div className="field">
        <label htmlFor="c-message">Messaggio</label>
        <textarea id="c-message" name="message" className="textarea" required minLength={5} maxLength={1500} />
        <span className="field-help">Per tutelare la tua privacy non inserire dati sanitari e non allegare referti: potrai mostrarli in visita.</span>
      </div>
      <input className="hp" tabIndex={-1} autoComplete="off" name="website" aria-hidden />
      <label className="check">
        <input type="checkbox" name="privacy" required />
        <span>
          Ho letto l&apos;<Link href="/privacy-policy">informativa privacy</Link> e acconsento al trattamento dei dati per ricevere una risposta.
        </span>
      </label>
      {state.status === "error" && (
        <div className="alert alert-error" role="alert">
          {state.msg}
        </div>
      )}
      <div>
        <button className="btn btn-primary" disabled={state.status === "sending"}>
          {state.status === "sending" ? "Invio in corso…" : "Invia messaggio"}
        </button>
      </div>
    </form>
  );
}
