import { PageHero } from "@/components/ui";
import { pageMeta } from "@/lib/seo";
import CookieSettingsLink from "@/components/CookieSettingsLink";

export const metadata = pageMeta({ title: "Cookie Policy", description: "Informazioni sui cookie e sugli strumenti di tracciamento utilizzati dal sito.", path: "/cookie-policy" });

export default function Page() {
  return (
    <>
      <PageHero title="Cookie Policy" lead="Linee guida del Garante Privacy sui cookie e altri strumenti di tracciamento (10 giugno 2021)." crumbs={[{ name: "Cookie Policy", path: "/cookie-policy" }]} />
      <section className="section-tight">
        <div className="container prose">
          <p className="notice">Bozza da verificare a cura del titolare del trattamento prima della pubblicazione.</p>
          <h2>Cookie e archiviazione tecnici</h2>
          <ul>
            <li><b>bg-consent</b> (archiviazione locale del browser): memorizza le tue scelte sui cookie. Durata: fino a cancellazione o nuova versione dell&apos;informativa.</li>
            <li><b>bg_admin</b>: cookie di sessione dell&apos;area amministrativa riservata al personale (8 ore). Non viene mai impostato ai visitatori.</li>
          </ul>
          <p>Per questi strumenti non è richiesto il consenso.</p>
          <h2>Contenuti di terze parti (funzionali)</h2>
          <p>Solo con il tuo consenso il sito carica la mappa di Google Maps, che può impostare cookie propri secondo l&apos;informativa di Google. Senza consenso viene mostrato un collegamento esterno.</p>
          <h2>Cookie di profilazione e statistiche</h2>
          <p>Il sito non utilizza cookie di profilazione né strumenti di statistica di terze parti. Se in futuro venissero introdotti, saranno attivati solo previo consenso e l&apos;informativa verrà aggiornata.</p>
          <h2>Gestisci le preferenze</h2>
          <p>Puoi modificare in qualsiasi momento le tue scelte: <CookieSettingsLink /></p>
        </div>
      </section>
    </>
  );
}
