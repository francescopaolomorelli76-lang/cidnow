"use client";
import { useCallback, useEffect, useMemo, useState } from "react";
import { COLLECTIONS, type CollectionDef, type FieldDef } from "./schemas";
import { STATUS_LABEL, formatDateIt, addDays, romeNow, type Booking, type BookingStatus } from "@/lib/booking-shared";
import { DEFAULT_SETTINGS, type Settings } from "@/lib/content";
import { STATIC_PREVIEW } from "@/components/forms";
import { LogoMark } from "@/components/Logo";

type Me = { user: { id: string; email: string; name: string; role: "admin" | "segreteria" | "editor" }; permissions: string[] | "*"; store: string; email: boolean; calendarFeed: boolean };
type Section = { id: string; label: string; perm: string; group: string };

const SECTIONS: Section[] = [
  { id: "dashboard", label: "Panoramica", perm: "", group: "Agenda" },
  { id: "bookings", label: "Richieste di appuntamento", perm: "bookings", group: "Agenda" },
  { id: "calendar", label: "Calendario", perm: "calendar", group: "Agenda" },
  { id: "availability", label: "Disponibilità", perm: "availability", group: "Agenda" },
  { id: "hours", label: "Orari di apertura", perm: "hours", group: "Agenda" },
  { id: "messages", label: "Messaggi", perm: "messages", group: "Agenda" },
  { id: "communications", label: "Comunicazioni", perm: "communications", group: "Agenda" },
  ...COLLECTIONS.map((c) => ({ id: `c:${c.name}`, label: c.label, perm: c.permission, group: "Contenuti" })),
  { id: "media", label: "Fotografie e media", perm: "media", group: "Contenuti" },
  { id: "video", label: "Video della homepage", perm: "settings", group: "Sito" },
  { id: "settings", label: "Impostazioni", perm: "settings", group: "Sito" },
  { id: "users", label: "Utenti e ruoli", perm: "users", group: "Sicurezza" },
  { id: "audit", label: "Registro operazioni", perm: "audit", group: "Sicurezza" },
  { id: "backup", label: "Backup e ripristino", perm: "backup", group: "Sicurezza" },
];

async function api<T = unknown>(url: string, init?: RequestInit): Promise<T> {
  const res = await fetch(url, { ...init, headers: { "Content-Type": "application/json", ...(init?.headers || {}) } });
  const data = await res.json().catch(() => ({}));
  if (!res.ok) throw new Error((data as { error?: string }).error || `Errore ${res.status}`);
  return data as T;
}

export default function AdminApp() {
  const [me, setMe] = useState<Me | null | undefined>(undefined);
  const [section, setSection] = useState("dashboard");
  const [toast, setToast] = useState("");
  const [menu, setMenu] = useState(false);
  const notify = useCallback((m: string) => {
    setToast(m);
    setTimeout(() => setToast(""), 3500);
  }, []);
  useEffect(() => {
    if (STATIC_PREVIEW) return setMe(null);
    api<Me>("/api/admin/me")
      .then(setMe)
      .catch(() => setMe(null));
  }, []);
  if (me === undefined) return <div className="admin-main">Caricamento…</div>;
  if (!me) return <Login onDone={setMe} />;
  const can = (p: string) => !p || me.permissions === "*" || me.permissions.includes(p);
  const visible = SECTIONS.filter((s) => can(s.perm));
  const groups = Array.from(new Set(visible.map((s) => s.group)));
  return (
    <div className="admin">
      <nav className={menu ? "admin-side is-open" : "admin-side"} aria-label="Sezioni del pannello">
        <div style={{ display: "flex", gap: 10, alignItems: "center", padding: "4px 8px 14px", color: "#fff" }}>
          <LogoMark />
          <div style={{ lineHeight: 1.2 }}>
            <b style={{ fontFamily: "var(--font-display)" }}>Pannello</b>
            <div style={{ fontSize: "0.75rem", color: "#9fb0c8" }}>{me.user.name}</div>
          </div>
        </div>
        <button className="admin-toggle" aria-expanded={menu} onClick={() => setMenu(!menu)}>
          {menu ? "Chiudi" : "Menu"}
        </button>
        <div className="admin-links">
        {groups.map((g) => (
          <div key={g} style={{ display: "grid", gap: 2 }}>
            <span className="group">{g}</span>
            {visible
              .filter((s) => s.group === g)
              .map((s) => (
                <button
                  key={s.id}
                  className={section === s.id ? "is-active" : ""}
                  aria-current={section === s.id ? "page" : undefined}
                  onClick={() => {
                    setSection(s.id);
                    setMenu(false);
                  }}
                >
                  {s.label}
                </button>
              ))}
          </div>
        ))}
        <button
          style={{ marginTop: 16 }}
          onClick={async () => {
            await api("/api/admin/logout", { method: "POST" }).catch(() => null);
            setMe(null);
          }}
        >
          Esci
        </button>
        <a href="/" style={{ padding: "8px 12px", fontSize: "0.85rem", color: "#9fb0c8" }}>
          ← Vai al sito
        </a>
        </div>
      </nav>
      <main className="admin-main">
        {section === "dashboard" && <Dashboard me={me} go={setSection} />}
        {section === "bookings" && <Bookings notify={notify} />}
        {section === "calendar" && <Calendar me={me} />}
        {section === "availability" && <SettingsForm notify={notify} part="availability" />}
        {section === "hours" && <SettingsForm notify={notify} part="hours" />}
        {section === "communications" && <SettingsForm notify={notify} part="communications" />}
        {section === "video" && <SettingsForm notify={notify} part="video" />}
        {section === "settings" && <SettingsForm notify={notify} part="general" />}
        {section === "messages" && <Messages notify={notify} />}
        {section.startsWith("c:") && <CollectionEditor key={section} def={COLLECTIONS.find((c) => `c:${c.name}` === section)!} notify={notify} />}
        {section === "media" && <Media notify={notify} />}
        {section === "users" && <Users notify={notify} me={me} />}
        {section === "audit" && <Audit />}
        {section === "backup" && <Backup notify={notify} />}
      </main>
      {toast && (
        <div role="status" style={{ position: "fixed", right: 20, bottom: 20, zIndex: 100, background: "var(--navy)", color: "#fff", padding: "12px 18px", borderRadius: 14, boxShadow: "var(--shadow-2)" }}>
          {toast}
        </div>
      )}
    </div>
  );
}

function Login({ onDone }: { onDone: (m: Me) => void }) {
  const [err, setErr] = useState("");
  const [busy, setBusy] = useState(false);
  return (
    <div style={{ minHeight: "100svh", display: "grid", placeItems: "center", padding: 16, background: "linear-gradient(180deg,#0a1d3c,#06142b)" }}>
      <form
        className="card"
        style={{ width: "min(420px,100%)", padding: 32, display: "grid", gap: 16 }}
        onSubmit={async (e) => {
          e.preventDefault();
          if (STATIC_PREVIEW) return setErr("Anteprima statica: il pannello amministrativo è attivo solo nel sito pubblicato (server Next.js).");
          const f = new FormData(e.currentTarget);
          setBusy(true);
          setErr("");
          try {
            await api("/api/admin/login", { method: "POST", body: JSON.stringify({ email: f.get("email"), password: f.get("password") }) });
            onDone(await api<Me>("/api/admin/me"));
          } catch (x) {
            setErr((x as Error).message);
          }
          setBusy(false);
        }}
      >
        <LogoMark />
        <h1 style={{ fontSize: "1.6rem" }}>Area riservata</h1>
        <p style={{ color: "var(--muted)", fontSize: "0.92rem" }}>Accesso per il personale dello studio.</p>
        <div className="field">
          <label htmlFor="l-email">Email</label>
          <input id="l-email" name="email" type="email" className="input" required autoComplete="username" />
        </div>
        <div className="field">
          <label htmlFor="l-pw">Password</label>
          <input id="l-pw" name="password" type="password" className="input" required autoComplete="current-password" />
        </div>
        {err && <div className="alert alert-error">{err}</div>}
        <button className="btn btn-primary" disabled={busy}>
          {busy ? "Accesso…" : "Accedi"}
        </button>
      </form>
    </div>
  );
}

function Head({ title, children }: { title: string; children?: React.ReactNode }) {
  return (
    <div style={{ display: "flex", flexWrap: "wrap", justifyContent: "space-between", alignItems: "center", gap: 12 }}>
      <h1 style={{ fontSize: "1.6rem" }}>{title}</h1>
      <div style={{ display: "flex", gap: 8, flexWrap: "wrap" }}>{children}</div>
    </div>
  );
}

function useList<T>(name: string) {
  const [items, setItems] = useState<T[] | null>(null);
  const [err, setErr] = useState("");
  const load = useCallback(() => {
    api<{ items: T[] }>(`/api/admin/collections/${name}`)
      .then((d) => setItems(d.items))
      .catch((e) => setErr(e.message));
  }, [name]);
  useEffect(load, [load]);
  return { items, err, load, setItems };
}

function Dashboard({ me, go }: { me: Me; go: (s: string) => void }) {
  const can = (p: string) => me.permissions === "*" || me.permissions.includes(p);
  const { items } = useList<Booking>(can("bookings") ? "bookings" : "faq");
  const bookings = can("bookings") ? (items as Booking[] | null) ?? [] : [];
  const today = romeNow().date;
  const pending = bookings.filter((b) => ["richiesta", "spostamento_richiesto", "annullamento_richiesto"].includes(b.status));
  const todays = bookings.filter((b) => b.status === "confermato" && b.date === today);
  return (
    <>
      <Head title={`Buongiorno, ${me.user.name}`} />
      <div className="grid-4">
        {[
          { n: pending.length, l: "Richieste da gestire", s: "bookings" },
          { n: todays.length, l: "Appuntamenti oggi", s: "calendar" },
          { n: bookings.filter((b) => b.status === "confermato" && b.date >= today).length, l: "Appuntamenti futuri", s: "calendar" },
        ].map((x) => (
          <button key={x.l} className="admin-card" style={{ textAlign: "left", cursor: "pointer", font: "inherit" }} onClick={() => go(x.s)}>
            <b style={{ font: "700 2.2rem/1 var(--font-display)", color: "var(--navy)" }}>{x.n}</b>
            <div style={{ color: "var(--muted)" }}>{x.l}</div>
          </button>
        ))}
      </div>
      <div className="admin-card" style={{ display: "grid", gap: 8, fontSize: "0.9rem", color: "var(--muted)" }}>
        <b style={{ color: "var(--navy)" }}>Stato del sistema</b>
        <span>Archivio dati: {me.store === "supabase" ? "Supabase (database gestito)" : "file locali (sviluppo / server con disco persistente)"}</span>
        <span>Invio email: {me.email ? "attivo" : "non configurato — le email non vengono inviate"}</span>
        <span>Feed calendario: {me.calendarFeed ? "attivo (/api/calendar?key=…)" : "non configurato"}</span>
      </div>
    </>
  );
}

const STATUS_ACTIONS: { s: BookingStatus; l: string }[] = [
  { s: "confermato", l: "Conferma" },
  { s: "rifiutato", l: "Non disponibile" },
  { s: "annullato", l: "Annulla" },
  { s: "completato", l: "Completato" },
];

function Bookings({ notify }: { notify: (m: string) => void }) {
  const { items, err, load } = useList<Booking>("bookings");
  const [filter, setFilter] = useState<"attive" | "tutte">("attive");
  const [edit, setEdit] = useState<Booking | null>(null);
  const list = (items ?? []).filter((b) => filter === "tutte" || ["richiesta", "spostamento_richiesto", "annullamento_richiesto", "confermato"].includes(b.status)).sort((a, b) => (a.date + a.time).localeCompare(b.date + b.time));
  return (
    <>
      <Head title="Richieste di appuntamento">
        <button className={filter === "attive" ? "chip is-active" : "chip"} onClick={() => setFilter("attive")}>
          Attive
        </button>
        <button className={filter === "tutte" ? "chip is-active" : "chip"} onClick={() => setFilter("tutte")}>
          Tutte
        </button>
      </Head>
      {err && <div className="alert alert-error">{err}</div>}
      <div className="admin-card" style={{ overflowX: "auto" }}>
        {list.length === 0 ? (
          <p style={{ color: "var(--muted)" }}>Nessuna richiesta.</p>
        ) : (
          <table className="admin-table">
            <thead>
              <tr>
                <th>Codice</th>
                <th>Paziente</th>
                <th>Quando</th>
                <th>Trattamento</th>
                <th>Stato</th>
                <th />
              </tr>
            </thead>
            <tbody>
              {list.map((b) => (
                <tr key={b.id}>
                  <td>
                    <b>{b.code}</b>
                    <div style={{ fontSize: "0.75rem", color: "var(--muted)" }}>{new Date(b.createdAt).toLocaleString("it-IT")}</div>
                  </td>
                  <td>
                    {b.firstName} {b.lastName}
                    <div style={{ fontSize: "0.8rem" }}>
                      <a href={`tel:${b.phone}`}>{b.phone}</a> · <a href={`mailto:${b.email}`}>{b.email}</a>
                    </div>
                    {b.notes && <div style={{ fontSize: "0.8rem", color: "var(--muted)" }}>“{b.notes}”</div>}
                  </td>
                  <td>
                    {formatDateIt(b.date)}
                    <div style={{ fontSize: "0.8rem", color: "var(--muted)" }}>{b.time || `preferenza: ${b.band}`}</div>
                  </td>
                  <td>{b.treatment}</td>
                  <td>
                    <span className={`status status-${b.status}`}>{STATUS_LABEL[b.status]}</span>
                  </td>
                  <td>
                    <button className="btn btn-ghost btn-sm" onClick={() => setEdit(b)}>
                      Gestisci
                    </button>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        )}
      </div>
      {edit && (
        <BookingDialog
          b={edit}
          onClose={() => setEdit(null)}
          onSaved={() => {
            setEdit(null);
            load();
            notify("Richiesta aggiornata");
          }}
        />
      )}
    </>
  );
}

function BookingDialog({ b, onClose, onSaved }: { b: Booking; onClose: () => void; onSaved: () => void }) {
  const [date, setDate] = useState(b.date);
  const [time, setTime] = useState(b.time);
  const [note, setNote] = useState(b.staffNote || "");
  const [notifyPatient, setNotifyPatient] = useState(true);
  const [err, setErr] = useState("");
  async function set(status: BookingStatus) {
    setErr("");
    try {
      await api(`/api/admin/bookings/${b.id}`, { method: "PATCH", body: JSON.stringify({ status, date, time, staffNote: note, notifyPatient }) });
      onSaved();
    } catch (e) {
      setErr((e as Error).message);
    }
  }
  return (
    <div role="dialog" aria-modal="true" style={{ position: "fixed", inset: 0, zIndex: 90, background: "rgba(4,12,28,.5)", display: "grid", placeItems: "center", padding: 16 }}>
      <div className="admin-card" style={{ width: "min(560px,100%)", display: "grid", gap: 14, maxHeight: "90vh", overflowY: "auto" }}>
        <Head title={`${b.code} · ${b.firstName} ${b.lastName}`} />
        <div className="form-row">
          <div className="field">
            <label>Data</label>
            <input type="date" className="input" value={date} onChange={(e) => setDate(e.target.value)} />
          </div>
          <div className="field">
            <label>Orario</label>
            <input type="time" className="input" value={time} onChange={(e) => setTime(e.target.value)} step={300} />
          </div>
        </div>
        <div className="field">
          <label>Nota per il paziente (inclusa nell&apos;email)</label>
          <textarea className="textarea" value={note} maxLength={300} onChange={(e) => setNote(e.target.value)} />
        </div>
        <label className="check">
          <input type="checkbox" checked={notifyPatient} onChange={(e) => setNotifyPatient(e.target.checked)} /> Invia email al paziente
        </label>
        {err && <div className="alert alert-error">{err}</div>}
        <div style={{ display: "flex", flexWrap: "wrap", gap: 8 }}>
          {STATUS_ACTIONS.map((a) => (
            <button key={a.s} className={a.s === "confermato" ? "btn btn-primary btn-sm" : "btn btn-ghost btn-sm"} onClick={() => set(a.s)}>
              {a.l}
            </button>
          ))}
          <button className="btn btn-ghost btn-sm" onClick={onClose} style={{ marginLeft: "auto" }}>
            Chiudi
          </button>
        </div>
        <details>
          <summary style={{ cursor: "pointer", fontWeight: 600 }}>Cronologia</summary>
          <ul style={{ fontSize: "0.85rem", color: "var(--muted)" }}>
            {b.history.map((h, i) => (
              <li key={i}>
                {new Date(h.at).toLocaleString("it-IT")} — {h.by}: {h.action}
                {h.note ? ` (${h.note})` : ""}
              </li>
            ))}
          </ul>
        </details>
      </div>
    </div>
  );
}

function Calendar({ me }: { me: Me }) {
  const { items } = useList<Booking>("bookings");
  const [start, setStart] = useState(() => {
    const t = romeNow().date;
    const d = new Date(t + "T00:00:00Z").getUTCDay();
    return addDays(t, d === 0 ? -6 : 1 - d);
  });
  const days = Array.from({ length: 7 }, (_, i) => addDays(start, i));
  const confirmed = (items ?? []).filter((b) => b.status === "confermato");
  return (
    <>
      <Head title="Calendario">
        <button className="btn btn-ghost btn-sm" onClick={() => setStart(addDays(start, -7))}>
          ‹ Settimana precedente
        </button>
        <button className="btn btn-ghost btn-sm" onClick={() => setStart(addDays(start, 7))}>
          Settimana successiva ›
        </button>
      </Head>
      <div className="admin-card">
        <div className="week">
          {days.map((d) => (
            <div key={d} className="week-day">
              <h4>{formatDateIt(d).split(" ").slice(0, 3).join(" ")}</h4>
              {confirmed
                .filter((b) => b.date === d)
                .sort((a, b) => a.time.localeCompare(b.time))
                .map((b) => (
                  <div key={b.id} className="week-ev">
                    {b.time} · {b.firstName} {b.lastName[0]}.
                    <div style={{ fontWeight: 500, fontSize: "0.75rem" }}>{b.treatment}</div>
                  </div>
                ))}
            </div>
          ))}
        </div>
      </div>
      <div className="admin-card" style={{ fontSize: "0.9rem", color: "var(--muted)" }}>
        <b style={{ color: "var(--navy)" }}>Integrazione con il calendario dello studio</b>
        <p>
          {me.calendarFeed
            ? "Sottoscrivi il feed iCalendar /api/calendar?key=CALENDAR_FEED_TOKEN in Google Calendar, Apple Calendar o Outlook per vedere gli appuntamenti confermati."
            : "Imposta CALENDAR_FEED_TOKEN nelle variabili d'ambiente per attivare il feed iCalendar da sottoscrivere in Google Calendar, Apple Calendar o Outlook. Per l'integrazione bidirezionale con il gestionale vedi docs/INTEGRAZIONI.md."}
        </p>
      </div>
    </>
  );
}

function SettingsForm({ notify, part }: { notify: (m: string) => void; part: "availability" | "hours" | "communications" | "video" | "general" }) {
  const [s, setS] = useState<Settings | null>(null);
  const [err, setErr] = useState("");
  useEffect(() => {
    api<{ items: Settings[] }>("/api/admin/collections/settings")
      .then((d) => setS({ ...DEFAULT_SETTINGS, ...(d.items[0] || {}), availability: { ...DEFAULT_SETTINGS.availability, ...(d.items[0]?.availability || {}) } }))
      .catch((e) => setErr(e.message));
  }, []);
  if (err) return <div className="alert alert-error">{err}</div>;
  if (!s) return <p>Caricamento…</p>;
  const save = async (patch: Partial<Settings>) => {
    try {
      await api("/api/admin/collections/settings", { method: "POST", body: JSON.stringify(patch) });
      notify("Impostazioni salvate");
    } catch (e) {
      notify((e as Error).message);
    }
  };
  const days = [
    ["1", "Lunedì"],
    ["2", "Martedì"],
    ["3", "Mercoledì"],
    ["4", "Giovedì"],
    ["5", "Venerdì"],
    ["6", "Sabato"],
    ["0", "Domenica"],
  ];
  const T = (label: string, key: keyof Settings, help?: string) => (
    <div className="field">
      <label>{label}</label>
      <input className="input" value={String(s[key] ?? "")} onChange={(e) => setS({ ...s, [key]: e.target.value })} />
      {help && <span className="field-help">{help}</span>}
    </div>
  );
  return (
    <div className="admin-card form">
      {part === "availability" && (
        <>
          <Head title="Disponibilità per le prenotazioni online" />
          <label className="check">
            <input type="checkbox" checked={s.availability.configured} onChange={(e) => setS({ ...s, availability: { ...s.availability, configured: e.target.checked } })} />
            Mostra ai pazienti gli orari effettivamente liberi (altrimenti raccogliamo solo una preferenza di data e fascia oraria)
          </label>
          <div className="form-row">
            <div className="field">
              <label>Durata slot (minuti)</label>
              <input type="number" className="input" min={10} max={120} value={s.availability.slotMinutes} onChange={(e) => setS({ ...s, availability: { ...s.availability, slotMinutes: Number(e.target.value) } })} />
            </div>
            <div className="field">
              <label>Preavviso minimo (ore)</label>
              <input type="number" className="input" min={0} value={s.availability.minNoticeHours} onChange={(e) => setS({ ...s, availability: { ...s.availability, minNoticeHours: Number(e.target.value) } })} />
            </div>
            <div className="field">
              <label>Giorni prenotabili in avanti</label>
              <input type="number" className="input" min={1} max={180} value={s.availability.maxDaysAhead} onChange={(e) => setS({ ...s, availability: { ...s.availability, maxDaysAhead: Number(e.target.value) } })} />
            </div>
          </div>
          {days.map(([k, l]) => (
            <div className="field" key={k}>
              <label>{l}</label>
              <input className="input" placeholder="es. 09:00-13:00,15:00-19:00 (vuoto = chiuso)" value={s.availability.weekly[k] || ""} onChange={(e) => setS({ ...s, availability: { ...s.availability, weekly: { ...s.availability.weekly, [k]: e.target.value } } })} />
            </div>
          ))}
          <div className="field">
            <label>Giorni di chiusura (uno per riga, AAAA-MM-GG)</label>
            <textarea className="textarea" value={s.availability.closures.join("\n")} onChange={(e) => setS({ ...s, availability: { ...s.availability, closures: e.target.value.split("\n").map((x) => x.trim()).filter(Boolean) } })} />
          </div>
          <button className="btn btn-primary" onClick={() => save({ availability: s.availability })}>
            Salva disponibilità
          </button>
        </>
      )}
      {part === "hours" && (
        <>
          <Head title="Orari di apertura" />
          {s.hours.map((h, i) => (
            <div key={h.day} className="form-row" style={{ alignItems: "end" }}>
              <label className="check">
                <input type="checkbox" checked={h.open} onChange={(e) => setS({ ...s, hours: s.hours.map((x, j) => (j === i ? { ...x, open: e.target.checked } : x)) })} /> {h.day} aperto
              </label>
              <input className="input" placeholder="09:00-13:00,15:00-19:00" value={h.slots} onChange={(e) => setS({ ...s, hours: s.hours.map((x, j) => (j === i ? { ...x, slots: e.target.value } : x)) })} />
            </div>
          ))}
          {T("Nota sugli orari", "hoursNote")}
          <button className="btn btn-primary" onClick={() => save({ hours: s.hours, hoursNote: s.hoursNote })}>
            Salva orari
          </button>
        </>
      )}
      {part === "communications" && (
        <>
          <Head title="Comunicazioni" />
          {T("Avviso in cima al sito", "announcement", "Es. chiusura per ferie, nuovi orari…")}
          <label className="check">
            <input type="checkbox" checked={s.announcementActive} onChange={(e) => setS({ ...s, announcementActive: e.target.checked })} /> Mostra l&apos;avviso
          </label>
          <button className="btn btn-primary" onClick={() => save({ announcement: s.announcement, announcementActive: s.announcementActive })}>
            Salva
          </button>
        </>
      )}
      {part === "video" && (
        <>
          <Head title="Video della homepage" />
          <p style={{ color: "var(--muted)" }}>Carica il filmato originale dello studio dalla sezione Media (MP4 H.264 o WebM, 8–20 secondi, senza audio, 1920×1080, idealmente sotto 8 MB) e incolla qui l&apos;indirizzo.</p>
          {T("Video desktop (URL)", "heroVideoUrl")}
          {T("Video smartphone, verticale (URL, facoltativo)", "heroVideoMobileUrl")}
          {T("Immagine di anteprima / poster (URL)", "heroPosterUrl")}
          <button className="btn btn-primary" onClick={() => save({ heroVideoUrl: s.heroVideoUrl, heroVideoMobileUrl: s.heroVideoMobileUrl, heroPosterUrl: s.heroPosterUrl })}>
            Salva
          </button>
        </>
      )}
      {part === "general" && (
        <>
          <Head title="Impostazioni del sito" />
          {T("Numero WhatsApp (formato internazionale, es. 39…)", "whatsapp")}
          {T("Facebook (URL)", "facebook")}
          {T("Instagram (URL)", "instagram")}
          {T("TikTok (URL)", "tiktok")}
          {T("Scheda recensioni Google (URL)", "googleReviewsUrl")}
          <label className="check">
            <input type="checkbox" checked={s.showCredit} onChange={(e) => setS({ ...s, showCredit: e.target.checked })} /> Mostra nel footer «Designed &amp; Developed by FPM Web Design Tech»
          </label>
          <button className="btn btn-primary" onClick={() => save({ whatsapp: s.whatsapp, facebook: s.facebook, instagram: s.instagram, tiktok: s.tiktok, googleReviewsUrl: s.googleReviewsUrl, showCredit: s.showCredit })}>
            Salva impostazioni
          </button>
        </>
      )}
    </div>
  );
}

function Messages({ notify }: { notify: (m: string) => void }) {
  const { items, load } = useList<{ id: string; name: string; email: string; phone: string; subject: string; message: string; read: boolean; createdAt: string }>("messages");
  return (
    <>
      <Head title="Messaggi dal modulo di contatto" />
      <div style={{ display: "grid", gap: 12 }}>
        {(items ?? []).length === 0 && <div className="admin-card">Nessun messaggio.</div>}
        {(items ?? []).map((m) => (
          <div key={m.id} className="admin-card" style={{ display: "grid", gap: 6, borderLeft: m.read ? undefined : "4px solid var(--emerald)" }}>
            <b>
              {m.subject} — {m.name}
            </b>
            <small style={{ color: "var(--muted)" }}>
              {new Date(m.createdAt).toLocaleString("it-IT")} · <a href={`mailto:${m.email}`}>{m.email}</a> {m.phone && `· ${m.phone}`}
            </small>
            <p style={{ whiteSpace: "pre-wrap" }}>{m.message}</p>
            <div style={{ display: "flex", gap: 8 }}>
              {!m.read && (
                <button
                  className="btn btn-ghost btn-sm"
                  onClick={async () => {
                    await api("/api/admin/collections/messages", { method: "POST", body: JSON.stringify({ ...m, read: true }) });
                    load();
                  }}
                >
                  Segna come letto
                </button>
              )}
              <button
                className="btn btn-ghost btn-sm"
                onClick={async () => {
                  if (!window.confirm("Eliminare il messaggio?")) return;
                  await api(`/api/admin/collections/messages?id=${m.id}`, { method: "DELETE" });
                  load();
                  notify("Messaggio eliminato");
                }}
              >
                Elimina
              </button>
            </div>
          </div>
        ))}
      </div>
    </>
  );
}

function toText(f: FieldDef, v: unknown): string {
  if (f.type === "lines") return ((v as string[]) || []).join("\n");
  if (f.type === "pairs") return ((v as Record<string, string>[]) || []).map((x) => `${x[f.keys![0]] ?? ""} | ${x[f.keys![1]] ?? ""}`).join("\n");
  if (f.type === "hotspots") return ((v as { to: string; yaw: number; pitch: number; label: string }[]) || []).map((h) => `${h.to} | ${h.yaw} | ${h.pitch} | ${h.label}`).join("\n");
  return v == null ? "" : String(v);
}
function fromText(f: FieldDef, t: string): unknown {
  const rows = t.split("\n").map((x) => x.trim()).filter(Boolean);
  if (f.type === "lines") return rows;
  if (f.type === "pairs")
    return rows.map((r) => {
      const [a, ...b] = r.split("|");
      return { [f.keys![0]]: a.trim(), [f.keys![1]]: b.join("|").trim() };
    });
  if (f.type === "hotspots")
    return rows.map((r) => {
      const [to, yaw, pitch, ...label] = r.split("|").map((x) => x.trim());
      return { to, yaw: Number(yaw) || 0, pitch: Number(pitch) || 0, label: label.join(" ") };
    });
  if (f.type === "number") return Number(t);
  return t;
}

function CollectionEditor({ def, notify }: { def: CollectionDef; notify: (m: string) => void }) {
  const { items, err, load } = useList<Record<string, unknown>>(def.name);
  const [current, setCurrent] = useState<Record<string, unknown> | null>(null);
  const [draft, setDraft] = useState<Record<string, string | boolean>>({});
  const [q, setQ] = useState("");
  const open = (doc: Record<string, unknown>) => {
    setCurrent(doc);
    const d: Record<string, string | boolean> = {};
    for (const f of def.fields) d[f.key] = f.type === "checkbox" ? Boolean(doc[f.key]) : toText(f, doc[f.key]);
    setDraft(d);
  };
  const list = useMemo(() => (items ?? []).filter((d) => !q || String(d[def.titleKey]).toLowerCase().includes(q.toLowerCase())), [items, q, def.titleKey]);
  async function save() {
    if (!current) return;
    const doc: Record<string, unknown> = { ...current };
    for (const f of def.fields) doc[f.key] = f.type === "checkbox" ? draft[f.key] : fromText(f, String(draft[f.key] ?? ""));
    for (const f of def.fields) if (f.required && !doc[f.key]) return notify(`Compila il campo «${f.label}»`);
    if ("slug" in doc && typeof doc.slug === "string") doc.slug = doc.slug.toLowerCase().replace(/[^a-z0-9-]+/g, "-").replace(/(^-|-$)/g, "");
    if (!doc.id && typeof doc.slug === "string") doc.id = doc.slug;
    try {
      await api(`/api/admin/collections/${def.name}`, { method: "POST", body: JSON.stringify(doc) });
      notify("Salvato");
      setCurrent(null);
      load();
    } catch (e) {
      notify((e as Error).message);
    }
  }
  async function del(id: string) {
    if (!window.confirm("Eliminare definitivamente questo elemento?")) return;
    await api(`/api/admin/collections/${def.name}?id=${encodeURIComponent(id)}`, { method: "DELETE" });
    notify("Eliminato");
    load();
  }
  if (current)
    return (
      <div className="admin-card form">
        <Head title={current.id ? `Modifica: ${String(current[def.titleKey] || "")}` : `Nuovo — ${def.label}`}>
          <button className="btn btn-ghost btn-sm" onClick={() => setCurrent(null)}>
            Annulla
          </button>
          <button className="btn btn-primary btn-sm" onClick={save}>
            Salva
          </button>
        </Head>
        {def.fields.map((f) => (
          <div key={f.key} className="field">
            {f.type === "checkbox" ? (
              <label className="check">
                <input type="checkbox" checked={Boolean(draft[f.key])} onChange={(e) => setDraft({ ...draft, [f.key]: e.target.checked })} /> {f.label}
              </label>
            ) : (
              <>
                <label htmlFor={`f-${f.key}`}>{f.label}</label>
                {f.type === "select" ? (
                  <select id={`f-${f.key}`} className="select" value={String(draft[f.key])} onChange={(e) => setDraft({ ...draft, [f.key]: e.target.value })}>
                    {f.options!.map((o) => (
                      <option key={o}>{o}</option>
                    ))}
                  </select>
                ) : ["textarea", "markdown", "lines", "pairs", "hotspots"].includes(f.type) ? (
                  <textarea id={`f-${f.key}`} className="textarea" style={{ minHeight: f.type === "markdown" ? 360 : 120, fontFamily: f.type === "markdown" ? "ui-monospace, monospace" : undefined }} value={String(draft[f.key])} onChange={(e) => setDraft({ ...draft, [f.key]: e.target.value })} />
                ) : (
                  <div style={{ display: "flex", gap: 8 }}>
                    <input id={`f-${f.key}`} className="input" type={f.type === "number" ? "number" : f.type === "date" ? "date" : "text"} value={String(draft[f.key])} onChange={(e) => setDraft({ ...draft, [f.key]: e.target.value })} />
                    {f.type === "media" && <UploadButton onUploaded={(url) => setDraft({ ...draft, [f.key]: url })} />}
                  </div>
                )}
              </>
            )}
            {f.help && <span className="field-help">{f.help}</span>}
          </div>
        ))}
      </div>
    );
  return (
    <>
      <Head title={def.label}>
        <input className="input" placeholder="Cerca…" value={q} onChange={(e) => setQ(e.target.value)} style={{ minHeight: 42, width: 220 }} />
        <button className="btn btn-primary btn-sm" onClick={() => open(def.newItem())}>
          + Nuovo
        </button>
      </Head>
      {err && <div className="alert alert-error">{err}</div>}
      <div className="admin-card">
        <table className="admin-table">
          <tbody>
            {list.map((d) => (
              <tr key={String(d.id)}>
                <td>
                  <b>{String(d[def.titleKey] || "(senza titolo)")}</b>
                  {def.subtitleKey && <div style={{ fontSize: "0.8rem", color: "var(--muted)" }}>{String(d[def.subtitleKey] ?? "")}</div>}
                </td>
                <td style={{ whiteSpace: "nowrap" }}>
                  {"reviewed" in d && <span className={`status ${d.reviewed ? "status-confermato" : "status-richiesta"}`}>{d.reviewed ? "Verificato" : "Da verificare"}</span>} {"published" in d && !d.published && <span className="status">Bozza</span>}
                </td>
                <td style={{ textAlign: "right", whiteSpace: "nowrap" }}>
                  <button className="btn btn-ghost btn-sm" onClick={() => open(d)}>
                    Modifica
                  </button>{" "}
                  <button className="btn btn-ghost btn-sm" onClick={() => del(String(d.id))}>
                    Elimina
                  </button>
                </td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>
    </>
  );
}

function UploadButton({ onUploaded }: { onUploaded: (url: string) => void }) {
  const [busy, setBusy] = useState(false);
  return (
    <label className="btn btn-ghost btn-sm" style={{ whiteSpace: "nowrap" }}>
      {busy ? "Caricamento…" : "Carica"}
      <input
        type="file"
        hidden
        accept="image/*,video/mp4,video/webm,.glb"
        onChange={async (e) => {
          const file = e.target.files?.[0];
          if (!file) return;
          setBusy(true);
          const fd = new FormData();
          fd.append("file", file);
          const res = await fetch("/api/admin/upload", { method: "POST", body: fd });
          const data = await res.json().catch(() => ({}));
          setBusy(false);
          if (res.ok) onUploaded(data.item.url);
          else window.alert(data.error || "Caricamento non riuscito");
        }}
      />
    </label>
  );
}

function Media({ notify }: { notify: (m: string) => void }) {
  const { items, load } = useList<{ id: string; url: string; type: string; originalName: string; size: number; createdAt: string }>("media");
  return (
    <>
      <Head title="Fotografie e media">
        <UploadButton
          onUploaded={() => {
            notify("File caricato");
            load();
          }}
        />
      </Head>
      <p style={{ color: "var(--muted)", fontSize: "0.9rem" }}>Usa solo fotografie e video autentici dello studio, con le relative liberatorie per le persone ritratte. Formati: JPG, PNG, WebP, AVIF, MP4, WebM, GLB (max 60 MB).</p>
      <div className="grid-4">
        {(items ?? []).map((m) => (
          <div key={m.id} className="admin-card" style={{ display: "grid", gap: 8 }}>
            {m.type.startsWith("image") ? (
              // eslint-disable-next-line @next/next/no-img-element
              <img src={m.url} alt="" style={{ aspectRatio: "4/3", objectFit: "cover", borderRadius: 10 }} />
            ) : (
              <div className="ph" style={{ aspectRatio: "4/3" }}>
                <span>{m.type}</span>
              </div>
            )}
            <small style={{ wordBreak: "break-all" }}>{m.originalName}</small>
            <div style={{ display: "flex", gap: 6, flexWrap: "wrap" }}>
              <button className="btn btn-ghost btn-sm" onClick={() => navigator.clipboard.writeText(m.url).then(() => notify("Indirizzo copiato"))}>
                Copia URL
              </button>
              <button
                className="btn btn-ghost btn-sm"
                onClick={async () => {
                  if (!window.confirm("Rimuovere dall'archivio media?")) return;
                  await api(`/api/admin/collections/media?id=${m.id}`, { method: "DELETE" });
                  load();
                }}
              >
                Rimuovi
              </button>
            </div>
          </div>
        ))}
      </div>
    </>
  );
}

function Users({ notify, me }: { notify: (m: string) => void; me: Me }) {
  const [items, setItems] = useState<{ id: string; email: string; name: string; role: string; active: boolean }[]>([]);
  const [form, setForm] = useState({ id: "", email: "", name: "", role: "segreteria", active: true, password: "" });
  const load = useCallback(() => {
    api<{ items: typeof items }>("/api/admin/users").then((d) => setItems(d.items));
  }, []);
  useEffect(load, [load]);
  return (
    <>
      <Head title="Utenti e ruoli" />
      <div className="admin-card" style={{ fontSize: "0.9rem", color: "var(--muted)" }}>
        <b style={{ color: "var(--navy)" }}>Ruoli</b>: Amministratore (tutto) · Segreteria (richieste, calendario, disponibilità, orari, messaggi, comunicazioni, FAQ) · Redazione (trattamenti, team, media, articoli, pubblicazioni, FAQ, tour).
      </div>
      <div className="admin-card">
        <table className="admin-table">
          <tbody>
            {items.map((u) => (
              <tr key={u.id}>
                <td>
                  <b>{u.name}</b>
                  <div style={{ fontSize: "0.8rem", color: "var(--muted)" }}>{u.email}</div>
                </td>
                <td>{u.role}</td>
                <td>{u.active ? "Attivo" : "Disattivato"}</td>
                <td style={{ textAlign: "right" }}>
                  <button className="btn btn-ghost btn-sm" onClick={() => setForm({ ...u, password: "" })}>
                    Modifica
                  </button>{" "}
                  {u.id !== me.user.id && (
                    <button
                      className="btn btn-ghost btn-sm"
                      onClick={async () => {
                        if (!window.confirm("Eliminare l'utente?")) return;
                        await api(`/api/admin/users?id=${u.id}`, { method: "DELETE" });
                        load();
                      }}
                    >
                      Elimina
                    </button>
                  )}
                </td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>
      <form
        className="admin-card form"
        onSubmit={async (e) => {
          e.preventDefault();
          try {
            await api("/api/admin/users", { method: "POST", body: JSON.stringify({ ...form, id: form.id || undefined }) });
            notify("Utente salvato");
            setForm({ id: "", email: "", name: "", role: "segreteria", active: true, password: "" });
            load();
          } catch (x) {
            notify((x as Error).message);
          }
        }}
      >
        <b>{form.id ? "Modifica utente" : "Nuovo utente"}</b>
        <div className="form-row">
          <input className="input" placeholder="Nome" value={form.name} onChange={(e) => setForm({ ...form, name: e.target.value })} required />
          <input className="input" type="email" placeholder="Email" value={form.email} onChange={(e) => setForm({ ...form, email: e.target.value })} required />
          <select className="select" value={form.role} onChange={(e) => setForm({ ...form, role: e.target.value })}>
            <option value="admin">Amministratore</option>
            <option value="segreteria">Segreteria</option>
            <option value="editor">Redazione</option>
          </select>
          <input className="input" type="password" placeholder={form.id ? "Nuova password (facoltativa)" : "Password (min. 12 caratteri)"} value={form.password} onChange={(e) => setForm({ ...form, password: e.target.value })} autoComplete="new-password" />
        </div>
        <label className="check">
          <input type="checkbox" checked={form.active} onChange={(e) => setForm({ ...form, active: e.target.checked })} /> Attivo
        </label>
        <button className="btn btn-primary">Salva utente</button>
      </form>
    </>
  );
}

function Audit() {
  const { items } = useList<{ id: string; at: string; user: string; action: string; target: string; details: string; ip: string }>("audit");
  return (
    <>
      <Head title="Registro operazioni" />
      <div className="admin-card" style={{ overflowX: "auto" }}>
        <table className="admin-table">
          <thead>
            <tr>
              <th>Data</th>
              <th>Utente</th>
              <th>Operazione</th>
              <th>Oggetto</th>
              <th>IP</th>
            </tr>
          </thead>
          <tbody>
            {(items ?? []).map((a) => (
              <tr key={a.id}>
                <td style={{ whiteSpace: "nowrap" }}>{new Date(a.at).toLocaleString("it-IT")}</td>
                <td>{a.user}</td>
                <td>{a.action}</td>
                <td>
                  {a.target} <span style={{ color: "var(--muted)" }}>{a.details}</span>
                </td>
                <td>{a.ip}</td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>
    </>
  );
}

function Backup({ notify }: { notify: (m: string) => void }) {
  return (
    <>
      <Head title="Backup e ripristino" />
      <div className="admin-card" style={{ display: "grid", gap: 12 }}>
        <p>Scarica una copia completa di contenuti, impostazioni, richieste, utenti e registro in formato JSON. Conservala in un luogo sicuro: contiene dati personali.</p>
        <a className="btn btn-primary" href="/api/admin/backup" style={{ justifySelf: "start" }}>
          Scarica backup
        </a>
      </div>
      <div className="admin-card" style={{ display: "grid", gap: 12 }}>
        <p>
          <b>Ripristino</b>: le collezioni contenute nel file sostituiscono quelle attuali. L&apos;operazione viene registrata.
        </p>
        <input
          type="file"
          accept="application/json"
          onChange={async (e) => {
            const f = e.target.files?.[0];
            if (!f || !window.confirm("Confermi il ripristino? I dati attuali delle collezioni presenti nel file verranno sostituiti.")) return;
            try {
              const r = await api<{ restored: string[] }>("/api/admin/backup", { method: "POST", body: await f.text() });
              notify(`Ripristinate: ${r.restored.join(", ")}`);
            } catch (x) {
              notify((x as Error).message);
            }
          }}
        />
      </div>
    </>
  );
}
