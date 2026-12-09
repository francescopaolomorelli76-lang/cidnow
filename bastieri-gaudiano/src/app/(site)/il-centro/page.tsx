import Link from "next/link";
import { PageHero, PhotoPlaceholder, SectionHead } from "@/components/ui";
import { IconArrow, IconHeart, IconShield, IconTooth, IconUsers } from "@/components/Icons";
import { pageMeta } from "@/lib/seo";
import { SITE } from "@/lib/site";

export const metadata = pageMeta({
  title: "Il centro — Studio dentistico a Matera dal 2008",
  description: "Il Centro Polispecialistico Dentale Bastieri & Gaudiano: ambienti moderni, team multidisciplinare e tecnologie digitali a Matera.",
  path: "/il-centro",
});

export default function Page() {
  return (
    <>
      <PageHero
        eyebrow="Il centro"
        title="Un punto di riferimento per la salute orale a Matera"
        lead={`Dal ${SITE.foundedYear} ci dedichiamo alla salute orale dei nostri pazienti con trattamenti completi, personalizzati e basati su tecnologie d'avanguardia.`}
        crumbs={[{ name: "Il centro", path: "/il-centro" }]}
      />
      <section className="section">
        <div className="container grid-2">
          <div style={{ display: "grid", gap: 18 }} className="reveal">
            <h2>La nostra filosofia</h2>
            <p className="lead">Ogni piano di cura viene progettato in base alle specifiche esigenze del paziente.</p>
            <p style={{ color: "var(--muted)" }}>
              Che si tratti di una semplice seduta di igiene o di una riabilitazione complessa, il nostro team multidisciplinare lavora con un solo obiettivo: il tuo benessere. Ascoltiamo, spieghiamo con chiarezza ogni passaggio e ti accompagniamo in tutto il percorso.
            </p>
            <div style={{ display: "flex", gap: 12, flexWrap: "wrap" }}>
              <Link href="/team" className="btn btn-navy">
                Conosci il team
              </Link>
              <Link href="/tour-virtuale" className="btn btn-ghost">
                Tour virtuale <IconArrow />
              </Link>
            </div>
          </div>
          <div className="reveal" style={{ display: "grid", gridTemplateColumns: "1fr 1fr", gap: 14 }}>
            <PhotoPlaceholder label="Foto autentica: sala d'attesa" ratio="3 / 4" />
            <PhotoPlaceholder label="Foto autentica: studio operativo" ratio="3 / 4" />
          </div>
        </div>
      </section>
      <section className="section-tight band-white">
        <div className="container">
          <SectionHead title="Cosa trovi al centro" />
          <div className="grid-4">
            {[
              { I: IconTooth, t: "Più specialità", p: "Prevenzione, conservativa, endodonzia, parodontologia, chirurgia, implantologia, protesi, estetica e ortodonzia." },
              { I: IconUsers, t: "Team multidisciplinare", p: "Professionisti che collaborano sullo stesso piano di cura." },
              { I: IconShield, t: "Sicurezza", p: "Protocolli rigorosi di igiene e sterilizzazione." },
              { I: IconHeart, t: "Comfort", p: "Spazi rilassanti e attenzione alle tue esigenze." },
            ].map(({ I, t, p }, i) => (
              <div key={t} className="card feature reveal" style={{ ["--d" as string]: `${i * 80}ms` }}>
                <span className="icon">
                  <I />
                </span>
                <h3>{t}</h3>
                <p>{p}</p>
              </div>
            ))}
          </div>
        </div>
      </section>
      <section className="section">
        <div className="container">
          <SectionHead title="Gli ambienti" lead="Le fotografie definitive saranno esclusivamente immagini autentiche dello studio." />
          <div className="grid-3">
            {["Reception", "Sala d'attesa", "Studi odontoiatrici", "Sala operativa", "Ambienti diagnostici", "Sterilizzazione"].map((l) => (
              <PhotoPlaceholder key={l} label={`Foto autentica: ${l}`} className="reveal" />
            ))}
          </div>
        </div>
      </section>
    </>
  );
}
