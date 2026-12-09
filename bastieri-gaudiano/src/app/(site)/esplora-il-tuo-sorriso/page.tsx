import { PageHero } from "@/components/ui";
import { pageMeta } from "@/lib/seo";
import ExperienceLoader from "./ExperienceLoader";

export const metadata = pageMeta({
  title: "Esplora il tuo sorriso — Dental 3D Experience",
  description: "Arcata dentale 3D interattiva: rotazione a 360°, numerazione FDI, anatomia del dente, patologie e animazioni di impianti, faccette e allineatori.",
  path: "/esplora-il-tuo-sorriso",
});

export default function Page() {
  return (
    <>
      <PageHero
        eyebrow="Dental 3D Experience"
        title="Esplora il tuo sorriso"
        lead="Un'arcata dentale tridimensionale da ruotare, ingrandire e sezionare. Scopri l'anatomia del dente, le principali patologie e come si svolgono alcuni trattamenti."
        crumbs={[{ name: "Dental 3D Experience", path: "/esplora-il-tuo-sorriso" }]}
      />
      <section className="section-tight">
        <div className="container">
          <ExperienceLoader />
        </div>
      </section>
      <section className="section-tight">
        <div className="container grid-3">
          {[
            { t: "Numerazione FDI", p: "Ogni dente è identificato da due cifre: la prima indica il quadrante (1 superiore destro, 2 superiore sinistro, 3 inferiore sinistro, 4 inferiore destro), la seconda la posizione dal centro." },
            { t: "Struttura del dente", p: "Lo smalto riveste la corona, la dentina ne costituisce la massa, la polpa contiene nervi e vasi e prosegue nei canali delle radici, ancorate all'osso." },
            { t: "Solo a scopo informativo", p: "I modelli sono rappresentazioni schematiche e le animazioni sono accelerate. Non sostituiscono la visita e non anticipano il risultato di un trattamento." },
          ].map((x) => (
            <div key={x.t} className="card feature reveal">
              <h3>{x.t}</h3>
              <p>{x.p}</p>
            </div>
          ))}
        </div>
      </section>
    </>
  );
}
