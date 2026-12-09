import Image from "next/image";
import { PageHero, PhotoPlaceholder, StudioPhoto } from "@/components/ui";
import { getTeam } from "@/lib/data";
import { pageMeta } from "@/lib/seo";

export const metadata = pageMeta({
  title: "Il nostro team",
  description: "I professionisti del Centro Polispecialistico Dentale Bastieri & Gaudiano di Matera.",
  path: "/team",
});

export default async function Page() {
  const team = await getTeam();
  return (
    <>
      <PageHero
        eyebrow="Il nostro team"
        title="Professionisti al servizio del tuo sorriso"
        lead="Un team multidisciplinare che collabora per offrirti cure efficaci e personalizzate."
        crumbs={[{ name: "Il nostro team", path: "/team" }]}
      />
      <section className="section-tight">
        <div className="container">
          <figure className="team-hero reveal">
            <StudioPhoto name="team" alt="Il team del Centro Bastieri & Gaudiano" ratio="16 / 9" priority pos="50% 20%" />
            <figcaption className="glass-panel">
              <b>Il team del centro</b>
              <span>Odontoiatri, igienisti, assistenti e segreteria: un unico gruppo per il tuo percorso di cura.</span>
            </figcaption>
          </figure>
          <div className="photo-strip">
            <StudioPhoto name="work-1" alt="Il team durante un trattamento" ratio="4 / 3" className="reveal" />
            <StudioPhoto name="hygiene" alt="Seduta di igiene orale" ratio="4 / 3" className="reveal" />
            <StudioPhoto name="staff-desk" alt="La segreteria dello studio" ratio="4 / 3" className="reveal" />
          </div>
        </div>
      </section>
      <section className="section">
        <div className="container grid-3">
          {team.map((m, i) => (
            <article key={m.id} className="card reveal" style={{ overflow: "hidden", ["--d" as string]: `${(i % 3) * 80}ms` }}>
              {m.photo ? (
                <div style={{ position: "relative", aspectRatio: "4 / 5" }}>
                  <Image src={m.photo} alt={m.name} fill sizes="(max-width: 700px) 100vw, 400px" style={{ objectFit: "cover" }} />
                </div>
              ) : (
                <PhotoPlaceholder label="Ritratto da inserire" ratio="4 / 5" className="rounded-none" />
              )}
              <div style={{ padding: 22, display: "grid", gap: 6 }}>
                <span className="pill">{m.role}</span>
                <h2 style={{ fontSize: "1.3rem" }}>{m.name}</h2>
                <p style={{ color: "var(--muted)", fontSize: "0.95rem" }}>{m.bio}</p>
              </div>
            </article>
          ))}
        </div>
      </section>
    </>
  );
}
