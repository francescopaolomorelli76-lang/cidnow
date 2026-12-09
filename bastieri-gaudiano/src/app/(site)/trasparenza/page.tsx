import { PageHero } from "@/components/ui";
import { pageMeta } from "@/lib/seo";
import { SITE } from "@/lib/site";

export const metadata = pageMeta({ title: "Trasparenza normativa", description: "Informazioni obbligatorie sulla struttura sanitaria, la direzione sanitaria e la copertura assicurativa.", path: "/trasparenza" });

export default function Page() {
  return (
    <>
      <PageHero title="Trasparenza normativa" lead="Informazioni sulla struttura, ai sensi della normativa vigente in materia di pubblicità sanitaria e trasparenza (L. 24/2017 e Codice Deontologico)." crumbs={[{ name: "Trasparenza normativa", path: "/trasparenza" }]} />
      <section className="section-tight">
        <div className="container prose">
          <p className="notice">Dati riportati dai materiali ricevuti: da verificare con lo studio prima della pubblicazione.</p>
          <h2>Struttura</h2>
          <p>{SITE.legalName} — {SITE.name}<br />{SITE.address.street}, {SITE.address.postalCode} {SITE.address.city} ({SITE.address.province})<br />P.IVA {SITE.legal.vat}</p>
          <h2>Direzione sanitaria</h2>
          <p>Direttore Sanitario: {SITE.legal.medicalDirector}, {SITE.legal.medicalDirectorRegistry}.</p>
          <h2>Copertura assicurativa (L. 24/2017, art. 10)</h2>
          <p>{SITE.legal.insurance}.</p>
          <h2>Contenuti del sito</h2>
          <p>Le informazioni pubblicate hanno finalità esclusivamente informative, sono redatte nel rispetto della normativa sulla pubblicità sanitaria e non costituiscono diagnosi, prescrizione né promessa di risultato. Immagini e modelli 3D sono rappresentazioni illustrative.</p>
        </div>
      </section>
    </>
  );
}
