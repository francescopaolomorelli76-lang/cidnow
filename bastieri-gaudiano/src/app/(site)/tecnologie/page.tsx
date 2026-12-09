import Link from "next/link";
import Media3D from "@/components/Media3D";
import { PageHero } from "@/components/ui";
import { IconArrow, IconCube, TECH_ICONS } from "@/components/Icons";
import { getTechnologies } from "@/lib/data";
import { pageMeta } from "@/lib/seo";

export const metadata = pageMeta({
  title: "Tecnologie — scanner intraorale e TAC 3D",
  description: "Scanner intraorale, TAC 3D e flusso digitale per diagnosi accurate e trattamenti pianificati al Centro Bastieri & Gaudiano di Matera.",
  path: "/tecnologie",
});

export default async function Page() {
  const tech = await getTechnologies();
  return (
    <>
      <PageHero
        eyebrow="Tecnologie"
        title="Diagnosi digitale, cure più precise"
        lead="Le tecnologie digitali ci aiutano a vedere meglio, pianificare con accuratezza e spiegarti ogni trattamento in modo chiaro."
        crumbs={[{ name: "Tecnologie", path: "/tecnologie" }]}
      />
      <section className="section">
        <div className="container" style={{ display: "grid", gap: 20 }}>
          {tech.map((t, i) => {
            const Icon = TECH_ICONS[t.icon] ?? IconCube;
            return (
              <article key={t.id} className="card reveal" style={{ padding: "clamp(22px,3vw,36px)", display: "grid", gap: 14, gridTemplateColumns: "auto minmax(0,1fr)", alignItems: "start", ["--d" as string]: `${i * 60}ms` }}>
                <span className="feature" style={{ padding: 0 }}>
                  <span className="icon">
                    <Icon />
                  </span>
                </span>
                <div style={{ display: "grid", gap: 8 }}>
                  <h2 style={{ fontSize: "clamp(1.3rem,2vw,1.6rem)" }}>{t.title}</h2>
                  <p style={{ color: "var(--muted)", maxWidth: "70ch" }}>{t.text}</p>
                </div>
              </article>
            );
          })}
        </div>
      </section>
      <section className="section band-navy">
        <div className="container grid-2">
          <div className="reveal" style={{ display: "grid", gap: 16 }}>
            <h2>Dalla scansione al modello 3D</h2>
            <p className="lead">I dati digitali permettono di visualizzare denti e strutture in tre dimensioni. Prova anche tu l&apos;esperienza interattiva.</p>
            <div>
              <Link href="/esplora-il-tuo-sorriso" className="btn btn-primary">
                Dental 3D Experience <IconArrow />
              </Link>
            </div>
          </div>
          <div className="reveal">
            <Media3D variant="anatomy" alt="Sezione anatomica 3D di un molare" dark height={460} />
          </div>
        </div>
      </section>
    </>
  );
}
