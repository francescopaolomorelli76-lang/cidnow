"use client";
import { useEffect, useRef, useState } from "react";
import Link from "next/link";
import { AnimatePresence, motion } from "motion/react";
import { SITE, directionsLink, whatsappLink } from "@/lib/site";
import type { OpeningDay } from "@/lib/content";
import { IconChat, IconClose, IconSend, IconTooth } from "./Icons";

/**
 * Assistente digitale a regole (nessun modello linguistico, nessun dato inviato a terzi).
 * Non formula diagnosi, non prescrive farmaci e non sostituisce il medico.
 */
type T = { slug: string; title: string; short: string };
type F = { q: string; a: string };
type Action = { label: string; href: string; primary?: boolean; external?: boolean };
type Msg = { from: "bot" | "user"; text: string; actions?: Action[] };

const KEYWORDS: Record<string, string[]> = {
  "igiene-orale": ["igiene", "pulizia", "tartaro", "detartrasi", "ablazione"],
  "sbiancamento-dentale": ["sbianc", "bianchi", "macchie", "ingialliti"],
  "conservativa-carie": ["carie", "otturaz", "buco", "cariato"],
  endodonzia: ["devitaliz", "endodon", "canal", "nervo", "pulpite"],
  parodontologia: ["gengiv", "piorrea", "parodont", "sanguin", "recession"],
  implantologia: ["impiant", "implant", "dente mancante", "titanio"],
  "protesi-dentali": ["protesi", "dentiera", "ponte"],
  "corone-dentali": ["corona", "capsula", "zirconia"],
  "faccette-estetiche": ["faccett", "estetic"],
  "ortodonzia-invisibile": ["allineat", "ortodon", "apparecchio", "storti", "invisalign", "mascherin"],
  "chirurgia-orale": ["giudizio", "estrazion", "togliere", "chirurg"],
};

const norm = (s: string) => s.toLowerCase().normalize("NFD").replace(/[̀-ͯ]/g, "");

export default function Assistant({ treatments, faq, hours, hoursNote, whatsapp }: { treatments: T[]; faq: F[]; hours: OpeningDay[]; hoursNote: string; whatsapp: string }) {
  const [open, setOpen] = useState(false);
  const [input, setInput] = useState("");
  const wa = whatsappLink(whatsapp);
  const contactActions: Action[] = [
    { label: `Chiama ${SITE.phone}`, href: `tel:${SITE.phoneE164}`, primary: true },
    ...(wa ? [{ label: "WhatsApp", href: wa, external: true }] : []),
    { label: "Scrivici", href: "/contatti#modulo" },
  ];
  const welcome: Msg = {
    from: "bot",
    text: "Ciao! Sono l'assistente digitale del Centro Bastieri & Gaudiano. Posso darti informazioni su trattamenti, orari e contatti, e guidarti nella richiesta di appuntamento.\n\nNon posso fare diagnosi né consigliare farmaci: per questo serve la visita.",
  };
  const [log, setLog] = useState<Msg[]>([welcome]);
  const end = useRef<HTMLDivElement>(null);
  useEffect(() => end.current?.scrollIntoView({ behavior: "smooth", block: "end" }), [log, open]);

  function reply(q: string): Msg {
    const n = norm(q);
    const has = (...w: string[]) => w.some((x) => n.includes(x));
    if (has("112", "respir", "deglut", "svenut", "emorragia", "gonfiore al viso", "gonfio il viso"))
      return { from: "bot", text: "Se hai difficoltà a respirare o deglutire, un gonfiore che si estende rapidamente o un sanguinamento che non si ferma, chiama subito il 112 o rivolgiti al pronto soccorso.", actions: [{ label: "Chiama il 112", href: "tel:112", primary: true }] };
    if (has("farmac", "antibiot", "antidolorific", "medicin", "pastigli", "ibuprofene", "tachipirina", "paracetamolo"))
      return { from: "bot", text: "Non posso indicare farmaci o dosaggi: possono farlo solo il medico o l'odontoiatra. Se hai dolore, contatta lo studio per una valutazione.", actions: contactActions };
    if (has("dolore", "male ", "mi fa male", "fa male", "urgen", "ascesso", "gonfi", "rotto", "spezzato", "caduto"))
      return { from: "bot", text: "Mi dispiace per il fastidio. Non posso valutare i sintomi a distanza: contatta lo studio, che ti indicherà come procedere il prima possibile. Se compaiono gonfiore esteso, febbre alta o difficoltà a respirare o deglutire, chiama il 112.", actions: contactActions };
    if (has("orari", "orario", "aperto", "apertura", "chiuso", "quando siete"))
      return {
        from: "bot",
        text: "Orari dello studio:\n" + hours.map((h) => `${h.day}: ${h.open ? h.slots || "su appuntamento" : "chiuso"}`).join("\n") + (hoursNote ? `\n\n${hoursNote}` : ""),
        actions: [{ label: "Prenota", href: "/prenota", primary: true }],
      };
    if (has("dove", "indirizzo", "arrivare", "parcheggi", "mappa", "indicazion"))
      return { from: "bot", text: `Siamo in ${SITE.address.street}, ${SITE.address.postalCode} ${SITE.address.city}.`, actions: [{ label: "Indicazioni stradali", href: directionsLink, primary: true, external: true }, { label: "Contatti", href: "/contatti" }] };
    if (has("whatsapp"))
      return wa
        ? { from: "bot", text: "Puoi scriverci su WhatsApp: ti risponderà la segreteria.", actions: [{ label: "Apri WhatsApp", href: wa, primary: true, external: true }] }
        : { from: "bot", text: "Il contatto WhatsApp sarà disponibile a breve. Nel frattempo puoi chiamarci o scriverci.", actions: contactActions };
    if (has("telefono", "numero", "chiamare", "email", "mail", "contatt", "segreteria", "operatore", "persona", "umano"))
      return { from: "bot", text: `Ti metto in contatto con la segreteria.\nTelefono: ${SITE.phone}\nEmail: ${SITE.email}`, actions: contactActions };
    if (has("prenot", "appuntament", "visita", "prima visita", "controllo"))
      return { from: "bot", text: "Puoi inviare una richiesta di appuntamento online in meno di un minuto: scegli il trattamento, la data e l'orario preferiti. La segreteria ti confermerà l'appuntamento.", actions: [{ label: "Richiedi appuntamento", href: "/prenota", primary: true }, ...contactActions.slice(0, 1)] };
    if (has("spost", "annull", "disdir", "cambiare appuntamento"))
      return { from: "bot", text: "Per spostare o annullare un appuntamento usa il link presente nell'email di riepilogo, oppure contatta la segreteria.", actions: contactActions };
    if (has("costo", "prezz", "quanto costa", "preventiv", "pagament", "rate", "finanzi"))
      return { from: "bot", text: "I costi dipendono dal piano di cura, che viene definito dopo la visita. La segreteria può darti tutte le informazioni su preventivi e modalità di pagamento.", actions: contactActions };
    for (const t of treatments) {
      const kw = KEYWORDS[t.slug] || [norm(t.title).split(" ")[0]];
      if (kw.some((k) => n.includes(k)))
        return { from: "bot", text: `${t.title}: ${t.short}\n\nOgni caso va valutato in visita.`, actions: [{ label: "Scopri di più", href: `/trattamenti/${t.slug}` }, { label: "Prenota", href: `/prenota?trattamento=${t.slug}`, primary: true }] };
    }
    if (has("trattament", "servizi", "cosa fate", "offrite"))
      return { from: "bot", text: "Ecco i trattamenti del centro:\n" + treatments.map((t) => `• ${t.title}`).join("\n"), actions: [{ label: "Tutti i trattamenti", href: "/trattamenti", primary: true }, { label: "Dental 3D", href: "/esplora-il-tuo-sorriso" }] };
    // FAQ: sovrapposizione di parole
    const words = n.split(/\W+/).filter((w) => w.length > 3);
    let best: F | null = null;
    let score = 0;
    for (const f of faq) {
      const fq = norm(f.q + " " + f.a);
      const s = words.filter((w) => fq.includes(w)).length;
      if (s > score) {
        score = s;
        best = f;
      }
    }
    if (best && score >= 2) return { from: "bot", text: best.a, actions: [{ label: "Tutte le FAQ", href: "/faq" }] };
    if (has("ciao", "buongiorno", "buonasera", "salve")) return { from: "bot", text: "Ciao! Come posso aiutarti?" };
    if (has("grazie")) return { from: "bot", text: "Grazie a te! Se hai bisogno, sono qui." };
    return { from: "bot", text: "Non sono sicuro di aver capito. Puoi chiedermi di orari, contatti, trattamenti o prenotazioni, oppure parlare direttamente con la segreteria.", actions: contactActions };
  }

  function send(text: string) {
    const q = text.trim();
    if (!q) return;
    setLog((l) => [...l, { from: "user", text: q }, reply(q)]);
    setInput("");
  }

  const quick = ["Prenotare una visita", "Orari", "Dove siete?", "Trattamenti", "Parlare con la segreteria"];

  return (
    <>
      <button className="assistant-fab" aria-label={open ? "Chiudi l'assistente" : "Apri l'assistente digitale"} aria-expanded={open} onClick={() => setOpen((o) => !o)}>
        {open ? <IconClose /> : <IconChat />}
        {!open && <span className="ping" aria-hidden />}
      </button>
      <AnimatePresence>
        {open && (
          <motion.section
            className="assistant"
            role="dialog"
            aria-label="Assistente digitale"
            initial={{ opacity: 0, scale: 0.92, y: 20 }}
            animate={{ opacity: 1, scale: 1, y: 0 }}
            exit={{ opacity: 0, scale: 0.94, y: 16 }}
            transition={{ duration: 0.4, ease: [0.22, 1, 0.36, 1] }}
          >
            <div className="assistant-head">
              <span className="avatar">
                <IconTooth className="w-5 h-5" />
              </span>
              <div>
                <b>Assistente digitale</b>
                <small>Informazioni e prenotazioni</small>
              </div>
              <button className="close" aria-label="Chiudi" onClick={() => setOpen(false)}>
                <IconClose className="w-5 h-5" />
              </button>
            </div>
            <div className="assistant-log" aria-live="polite">
              {log.map((m, i) => (
                <div key={i} style={{ display: "grid", gap: 8 }}>
                  <div className={`msg ${m.from}`}>{m.text}</div>
                  {m.actions && (
                    <div className="msg-actions">
                      {m.actions.map((a) =>
                        a.href.startsWith("/") ? (
                          <Link key={a.label} href={a.href} className={a.primary ? "primary" : ""} onClick={() => setOpen(false)}>
                            {a.label}
                          </Link>
                        ) : (
                          <a key={a.label} href={a.href} className={a.primary ? "primary" : ""} target={a.external ? "_blank" : undefined} rel={a.external ? "noopener noreferrer" : undefined}>
                            {a.label}
                          </a>
                        ),
                      )}
                    </div>
                  )}
                </div>
              ))}
              {log.length === 1 && (
                <div className="msg-actions">
                  {quick.map((q) => (
                    <button key={q} onClick={() => send(q)}>
                      {q}
                    </button>
                  ))}
                </div>
              )}
              <div ref={end} />
            </div>
            <form
              className="assistant-form"
              onSubmit={(e) => {
                e.preventDefault();
                send(input);
              }}
            >
              <label htmlFor="assistant-input" className="sr-only">
                Scrivi una domanda
              </label>
              <input id="assistant-input" value={input} onChange={(e) => setInput(e.target.value)} placeholder="Scrivi una domanda…" autoComplete="off" maxLength={300} />
              <button type="submit" aria-label="Invia">
                <IconSend className="w-5 h-5" />
              </button>
            </form>
            <p className="assistant-disclaimer">Non fornisce diagnosi né indicazioni sui farmaci. Non inserire dati sanitari.</p>
          </motion.section>
        )}
      </AnimatePresence>
    </>
  );
}
