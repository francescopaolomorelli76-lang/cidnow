"use client";
import Link from "next/link";
import { useEffect, useMemo, useRef, useState } from "react";
import { AnimatePresence, motion } from "motion/react";
import type { Availability } from "@/lib/content";
import { bookableDates, formatDateIt, weekday } from "@/lib/booking-shared";
import { SITE } from "@/lib/site";
import { postJson, STATIC_PREVIEW } from "./forms";
import { IconCalendar, IconPhone } from "./Icons";

type T = { slug: string; title: string; short: string };
const STEPS = ["Trattamento", "Data e orario", "I tuoi dati", "Conferma"];
const WD = ["dom", "lun", "mar", "mer", "gio", "ven", "sab"];

/**
 * Richiesta di appuntamento in 4 passaggi.
 * - Agende configurate dalla segreteria → orari effettivamente liberi.
 * - Agende non configurate → preferenza di data e fascia oraria.
 * In entrambi i casi la richiesta resta "in attesa" finché la segreteria non la conferma.
 */
export default function BookingWizard({ treatments, availability, initialTreatment }: { treatments: T[]; availability: Availability; initialTreatment?: string }) {
  const options = useMemo(() => [{ slug: "prima-visita", title: "Prima visita / controllo", short: "Valutazione generale e piano di cura personalizzato." }, ...treatments], [treatments]);
  const [step, setStep] = useState(0);
  const [treatment, setTreatment] = useState(initialTreatment && options.some((o) => o.slug === initialTreatment) ? initialTreatment : "");
  const dates = useMemo(() => bookableDates(availability), [availability]);
  const [date, setDate] = useState("");
  const [time, setTime] = useState("");
  const [band, setBand] = useState<"mattina" | "pomeriggio" | "indifferente">("indifferente");
  const [slots, setSlots] = useState<string[] | null>(null);
  const [form, setForm] = useState({ firstName: "", lastName: "", phone: "", email: "", notes: "", privacy: false, website: "" });
  const [sending, setSending] = useState(false);
  const [error, setError] = useState("");
  const [done, setDone] = useState<{ code: string; token: string } | null>(null);
  const started = useRef(Date.now());
  const top = useRef<HTMLDivElement>(null);
  const configured = availability.configured;

  useEffect(() => {
    if (initialTreatment && treatment) setStep(1);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  useEffect(() => {
    if (!configured || !date) return;
    setSlots(null);
    setTime("");
    if (STATIC_PREVIEW) return setSlots([]);
    fetch(`/api/booking/slots?date=${date}`)
      .then((r) => r.json())
      .then((d) => setSlots(d.slots || []))
      .catch(() => setSlots([]));
  }, [date, configured]);

  const go = (n: number) => {
    setError("");
    setStep(n);
    top.current?.scrollIntoView({ behavior: "smooth", block: "start" });
  };
  const tTitle = options.find((o) => o.slug === treatment)?.title ?? "";
  const canNext = [Boolean(treatment), Boolean(date && (!configured || time)), Boolean(form.firstName.trim().length > 1 && form.lastName.trim().length > 1 && /^[+\d][\d\s./-]{5,19}$/.test(form.phone.trim()) && /^\S+@\S+\.\S+$/.test(form.email.trim()) && form.privacy), true][step];

  async function submit() {
    setSending(true);
    setError("");
    const r = await postJson<{ code: string; token: string }>("/api/booking", {
      treatment,
      date,
      time: configured ? time : "",
      band: configured ? "" : band,
      ...form,
      startedAt: started.current,
    });
    setSending(false);
    if (r.ok) setDone(r.data);
    else setError(r.error);
  }

  if (done)
    return (
      <motion.div initial={{ opacity: 0, y: 12 }} animate={{ opacity: 1, y: 0 }} className="card" style={{ padding: "clamp(24px,4vw,40px)", display: "grid", gap: 16 }}>
        <span className="pill" style={{ justifySelf: "start" }}>
          Richiesta inviata
        </span>
        <h2>Grazie {form.firstName}, abbiamo ricevuto la tua richiesta</h2>
        <p className="lead">
          Codice richiesta: <b style={{ color: "var(--navy)" }}>{done.code}</b>
        </p>
        <div className="notice">
          Questa non è ancora una conferma: la segreteria verificherà la disponibilità e ti contatterà per confermare giorno e orario. Riceverai un riepilogo via email.
        </div>
        <div style={{ display: "flex", flexWrap: "wrap", gap: 10 }}>
          <Link className="btn btn-navy" href={`/appuntamento/${done.token}`}>
            Gestisci la richiesta
          </Link>
          <Link className="btn btn-ghost" href="/">
            Torna alla home
          </Link>
        </div>
        <p style={{ fontSize: "0.85rem", color: "var(--muted)" }}>Conserva il link di gestione: ti permette di chiedere lo spostamento o l&apos;annullamento.</p>
      </motion.div>
    );

  return (
    <div className="wizard" ref={top} style={{ scrollMarginTop: 100 }}>
      <ol className="wizard-steps" aria-label="Passaggi">
        {STEPS.map((s, i) => (
          <li key={s} className={i === step ? "is-active" : i < step ? "is-done" : ""} aria-current={i === step ? "step" : undefined}>
            <b>{i < step ? "✓" : i + 1}</b>
            {s}
          </li>
        ))}
      </ol>

      <AnimatePresence mode="wait">
        <motion.div key={step} initial={{ opacity: 0, x: 24 }} animate={{ opacity: 1, x: 0 }} exit={{ opacity: 0, x: -24 }} transition={{ duration: 0.35, ease: [0.22, 1, 0.36, 1] }} style={{ display: "grid", gap: 18 }}>
          {step === 0 && (
            <>
              <h2 style={{ fontSize: "1.5rem" }}>Per quale trattamento desideri un appuntamento?</h2>
              <div className="choice-grid" role="radiogroup" aria-label="Trattamento">
                {options.map((o) => (
                  <button key={o.slug} type="button" role="radio" aria-checked={treatment === o.slug} className={`choice${treatment === o.slug ? " is-selected" : ""}`} onClick={() => setTreatment(o.slug)}>
                    <b>{o.title}</b>
                    <span>{o.short}</span>
                  </button>
                ))}
              </div>
            </>
          )}

          {step === 1 && (
            <>
              <h2 style={{ fontSize: "1.5rem" }}>{configured ? "Scegli giorno e orario" : "Quando preferiresti venire?"}</h2>
              {!configured && <p style={{ color: "var(--muted)" }}>Indica una data e una fascia oraria preferite: la segreteria ti proporrà il primo orario disponibile.</p>}
              <div className="days" role="listbox" aria-label="Giorno">
                {dates.map((d) => {
                  const wd = weekday(d);
                  const closed = availability.closures.includes(d) || (configured ? !(availability.weekly[String(wd)] || "").trim() : wd === 0);
                  return (
                    <button key={d} type="button" role="option" aria-selected={date === d} disabled={closed} className={`day${date === d ? " is-selected" : ""}`} onClick={() => setDate(d)} aria-label={formatDateIt(d)}>
                      <small>{WD[wd]}</small>
                      <b>{Number(d.slice(8))}</b>
                      <small>{new Intl.DateTimeFormat("it-IT", { month: "short", timeZone: "UTC" }).format(new Date(d + "T00:00:00Z"))}</small>
                    </button>
                  );
                })}
              </div>
              {date && configured && (
                <div style={{ display: "grid", gap: 10 }}>
                  <p className="label" style={{ fontWeight: 600, color: "var(--navy)" }}>
                    Orari disponibili — {formatDateIt(date)}
                  </p>
                  {slots === null ? (
                    <p style={{ color: "var(--muted)" }}>Verifica disponibilità…</p>
                  ) : slots.length === 0 ? (
                    <p style={{ color: "var(--muted)" }}>Nessun orario disponibile in questa data. Scegli un altro giorno o chiama lo studio.</p>
                  ) : (
                    <div className="slots">
                      {slots.map((s) => (
                        <button key={s} type="button" className={`slot${time === s ? " is-selected" : ""}`} onClick={() => setTime(s)} aria-pressed={time === s}>
                          {s}
                        </button>
                      ))}
                    </div>
                  )}
                </div>
              )}
              {date && !configured && (
                <div style={{ display: "grid", gap: 10 }}>
                  <p style={{ fontWeight: 600, color: "var(--navy)" }}>Fascia oraria preferita — {formatDateIt(date)}</p>
                  <div className="choice-grid">
                    {(["mattina", "pomeriggio", "indifferente"] as const).map((b) => (
                      <button key={b} type="button" className={`choice${band === b ? " is-selected" : ""}`} onClick={() => setBand(b)} aria-pressed={band === b}>
                        <b style={{ textTransform: "capitalize" }}>{b}</b>
                      </button>
                    ))}
                  </div>
                </div>
              )}
            </>
          )}

          {step === 2 && (
            <div className="form">
              <h2 style={{ fontSize: "1.5rem" }}>I tuoi dati</h2>
              <p style={{ color: "var(--muted)" }}>Chiediamo solo i dati necessari per contattarti e confermare l&apos;appuntamento.</p>
              <div className="form-row">
                <Field id="b-fn" label="Nome" value={form.firstName} onChange={(v) => setForm({ ...form, firstName: v })} auto="given-name" />
                <Field id="b-ln" label="Cognome" value={form.lastName} onChange={(v) => setForm({ ...form, lastName: v })} auto="family-name" />
              </div>
              <div className="form-row">
                <Field id="b-ph" label="Telefono" type="tel" value={form.phone} onChange={(v) => setForm({ ...form, phone: v })} auto="tel" />
                <Field id="b-em" label="Email" type="email" value={form.email} onChange={(v) => setForm({ ...form, email: v })} auto="email" />
              </div>
              <div className="field">
                <label htmlFor="b-notes">Note per la segreteria (facoltative)</label>
                <textarea id="b-notes" className="textarea" maxLength={300} value={form.notes} onChange={(e) => setForm({ ...form, notes: e.target.value })} placeholder="Es. preferenze di orario, prima visita…" />
                <span className="field-help">Non inserire informazioni sanitarie: ne parlerai direttamente con il professionista.</span>
              </div>
              <input className="hp" tabIndex={-1} autoComplete="off" aria-hidden value={form.website} onChange={(e) => setForm({ ...form, website: e.target.value })} />
              <label className="check">
                <input type="checkbox" checked={form.privacy} onChange={(e) => setForm({ ...form, privacy: e.target.checked })} />
                <span>
                  Ho letto l&apos;<Link href="/privacy-policy" target="_blank">informativa privacy</Link> e acconsento al trattamento dei dati per la gestione della richiesta di appuntamento.
                </span>
              </label>
            </div>
          )}

          {step === 3 && (
            <div style={{ display: "grid", gap: 16 }}>
              <h2 style={{ fontSize: "1.5rem" }}>Controlla e invia</h2>
              <div className="summary">
                <dl>
                  <dt>Trattamento</dt>
                  <dd>{tTitle}</dd>
                  <dt>{configured ? "Data e ora" : "Preferenza"}</dt>
                  <dd>
                    {formatDateIt(date)}
                    {configured ? ` alle ${time}` : `, ${band}`}
                  </dd>
                  <dt>Nome</dt>
                  <dd>
                    {form.firstName} {form.lastName}
                  </dd>
                  <dt>Contatti</dt>
                  <dd>
                    {form.phone} · {form.email}
                  </dd>
                  {form.notes && (
                    <>
                      <dt>Note</dt>
                      <dd style={{ fontWeight: 500 }}>{form.notes}</dd>
                    </>
                  )}
                </dl>
              </div>
              <p className="notice">Stai inviando una richiesta: l&apos;appuntamento sarà valido solo dopo la conferma della segreteria.</p>
              {error && (
                <div className="alert alert-error" role="alert">
                  {error}
                </div>
              )}
            </div>
          )}
        </motion.div>
      </AnimatePresence>

      <div style={{ display: "flex", flexWrap: "wrap", gap: 10, justifyContent: "space-between", alignItems: "center", paddingTop: 8, borderTop: "1px solid var(--line)" }}>
        <div>
          {step > 0 && (
            <button className="btn btn-ghost" type="button" onClick={() => go(step - 1)}>
              Indietro
            </button>
          )}
        </div>
        <div style={{ display: "flex", gap: 10, flexWrap: "wrap" }}>
          <a href={`tel:${SITE.phoneE164}`} className="btn btn-ghost">
            <IconPhone /> Preferisci chiamare?
          </a>
          {step < 3 ? (
            <button className="btn btn-primary" type="button" disabled={!canNext} onClick={() => go(step + 1)} style={{ opacity: canNext ? 1 : 0.5 }}>
              Continua
            </button>
          ) : (
            <button className="btn btn-primary" type="button" disabled={sending} onClick={submit}>
              <IconCalendar /> {sending ? "Invio…" : "Invia richiesta"}
            </button>
          )}
        </div>
      </div>
    </div>
  );
}

function Field({ id, label, value, onChange, type = "text", auto }: { id: string; label: string; value: string; onChange: (v: string) => void; type?: string; auto?: string }) {
  return (
    <div className="field">
      <label htmlFor={id}>{label}</label>
      <input id={id} type={type} className="input" value={value} onChange={(e) => onChange(e.target.value)} autoComplete={auto} required maxLength={type === "email" ? 120 : 60} />
    </div>
  );
}
