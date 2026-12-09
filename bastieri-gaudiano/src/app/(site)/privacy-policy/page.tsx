import { PageHero } from "@/components/ui";
import { pageMeta } from "@/lib/seo";
import { SITE } from "@/lib/site";

export const metadata = pageMeta({ title: "Privacy Policy", description: "Informativa sul trattamento dei dati personali ai sensi del Regolamento (UE) 2016/679.", path: "/privacy-policy" });

/**
 * ⚠️ BOZZA: il testo definitivo deve essere redatto/validato dal titolare del trattamento
 * (eventualmente con il DPO o un consulente privacy) prima della pubblicazione.
 */
export default function Page() {
  return (
    <>
      <PageHero title="Informativa sulla privacy" lead="Ai sensi degli artt. 13 e 14 del Regolamento (UE) 2016/679 (GDPR)." crumbs={[{ name: "Privacy Policy", path: "/privacy-policy" }]} />
      <section className="section-tight">
        <div className="container prose">
          <p className="notice">Bozza da verificare e approvare a cura del titolare del trattamento prima della pubblicazione.</p>
          <h2>Titolare del trattamento</h2>
          <p>{SITE.legalName}, {SITE.address.street}, {SITE.address.postalCode} {SITE.address.city} — P.IVA {SITE.legal.vat} — email {SITE.email} — tel. {SITE.phone}.</p>
          <h2>Dati trattati</h2>
          <ul>
            <li>Dati di contatto forniti tramite il modulo di richiesta appuntamento (nome, cognome, telefono, email, preferenze di data e orario, note facoltative).</li>
            <li>Dati forniti tramite il modulo di contatto (nome, email, telefono facoltativo, messaggio).</li>
            <li>Dati tecnici di navigazione strettamente necessari al funzionamento e alla sicurezza del sito.</li>
          </ul>
          <p>Il sito non richiede e non raccoglie documentazione clinica, referti o immagini diagnostiche: tali informazioni vengono trattate esclusivamente in studio. Ti chiediamo di non inserire dati relativi alla salute nei campi liberi.</p>
          <h2>Finalità e basi giuridiche</h2>
          <ul>
            <li>Gestione delle richieste di appuntamento e delle comunicazioni collegate (conferme, promemoria, spostamenti): esecuzione di misure precontrattuali su richiesta dell&apos;interessato (art. 6.1.b GDPR).</li>
            <li>Risposta alle richieste di informazioni: art. 6.1.b GDPR.</li>
            <li>Sicurezza del sito e prevenzione degli abusi: legittimo interesse (art. 6.1.f GDPR).</li>
            <li>Adempimenti di legge: art. 6.1.c GDPR.</li>
          </ul>
          <h2>Conservazione</h2>
          <p>Le richieste di appuntamento e i messaggi sono conservati per il tempo necessario alla loro gestione e, successivamente, per il periodo indicato dal titolare (da definire, ad es. 12 mesi), salvo obblighi di legge.</p>
          <h2>Destinatari</h2>
          <p>Personale autorizzato dello studio e fornitori che agiscono come responsabili del trattamento (hosting, database, invio email), nominati ai sensi dell&apos;art. 28 GDPR. Elenco aggiornato disponibile su richiesta. Eventuali trasferimenti extra-UE avvengono con garanzie adeguate (artt. 44 e ss. GDPR).</p>
          <h2>Diritti dell&apos;interessato</h2>
          <p>Puoi esercitare i diritti di accesso, rettifica, cancellazione, limitazione, portabilità e opposizione (artt. 15-22 GDPR) scrivendo a {SITE.email}. Hai inoltre il diritto di proporre reclamo al Garante per la protezione dei dati personali (www.garanteprivacy.it).</p>
          <h2>Assistente digitale</h2>
          <p>L&apos;assistente digitale del sito funziona interamente nel browser: le domande digitate non vengono inviate a server o a servizi di terze parti.</p>
          <p style={{ color: "var(--muted)" }}>Ultimo aggiornamento: dicembre 2026.</p>
        </div>
      </section>
    </>
  );
}
