import Link from "next/link";
import { PageHero, TreatmentCard } from "@/components/ui";
import { getTreatments } from "@/lib/data";
import { pageMeta } from "@/lib/seo";
import { IconArrow } from "@/components/Icons";

export const metadata = pageMeta({
  title: "Trattamenti odontoiatrici a Matera",
  description: "Igiene, conservativa, endodonzia, parodontologia, implantologia, protesi, faccette, sbiancamento e ortodonzia invisibile al Centro Bastieri & Gaudiano di Matera.",
  path: "/trattamenti",
});

export default async function Page() {
  const treatments = await getTreatments();
  const cats = Array.from(new Set(treatments.map((t) => t.category)));
  return (
    <>
      <PageHero
        eyebrow="Trattamenti"
        title="Soluzioni complete per ogni esigenza dentale"
        lead="Ogni trattamento è illustrato con modelli 3D interattivi, le fasi principali e le domande più frequenti. Il piano di cura personalizzato viene sempre definito dopo la visita."
        crumbs={[{ name: "Trattamenti", path: "/trattamenti" }]}
      >
        <div style={{ display: "flex", flexWrap: "wrap", gap: 8 }}>
          {cats.map((c) => (
            <a key={c} href={`#${c.toLowerCase()}`} className="btn btn-glass btn-sm">
              {c}
            </a>
          ))}
        </div>
      </PageHero>
      <section className="section">
        <div className="container" style={{ display: "grid", gap: 64 }}>
          {cats.map((c) => (
            <div key={c} id={c.toLowerCase()} style={{ display: "grid", gap: 24 }}>
              <h2 className="reveal" style={{ fontSize: "clamp(1.5rem,2.6vw,2rem)" }}>
                {c}
              </h2>
              <div className="grid-3">
                {treatments
                  .filter((t) => t.category === c)
                  .map((t, i) => (
                    <TreatmentCard key={t.slug} t={t} i={i} />
                  ))}
              </div>
            </div>
          ))}
          <div className="card reveal" style={{ padding: 28, display: "flex", flexWrap: "wrap", justifyContent: "space-between", alignItems: "center", gap: 16 }}>
            <div style={{ display: "grid", gap: 6 }}>
              <h3>Non sai quale trattamento fa per te?</h3>
              <p style={{ color: "var(--muted)" }}>Prenota una prima visita: valuteremo insieme la soluzione più adatta.</p>
            </div>
            <Link href="/prenota?trattamento=prima-visita" className="btn btn-primary">
              Richiedi una prima visita <IconArrow />
            </Link>
          </div>
        </div>
      </section>
    </>
  );
}
