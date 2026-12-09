import { PageHero } from "@/components/ui";
import { IconBook, IconExternal } from "@/components/Icons";
import { getPublications } from "@/lib/data";
import { pageMeta } from "@/lib/seo";

export const metadata = pageMeta({
  title: "Pubblicazioni scientifiche",
  description: "Pubblicazioni e contributi scientifici dei professionisti del Centro Bastieri & Gaudiano.",
  path: "/pubblicazioni",
});

export default async function Page() {
  const pubs = await getPublications();
  return (
    <>
      <PageHero eyebrow="Pubblicazioni" title="Pubblicazioni e contributi scientifici" lead="Articoli, relazioni e contributi dei professionisti dello studio." crumbs={[{ name: "Pubblicazioni", path: "/pubblicazioni" }]} />
      <section className="section">
        <div className="container" style={{ display: "grid", gap: 16 }}>
          {pubs.length === 0 ? (
            <div className="card" style={{ padding: 32, display: "grid", gap: 10, justifyItems: "start" }}>
              <span className="feature" style={{ padding: 0 }}>
                <span className="icon">
                  <IconBook />
                </span>
              </span>
              <h2 style={{ fontSize: "1.4rem" }}>Sezione in aggiornamento</h2>
              <p style={{ color: "var(--muted)", maxWidth: "60ch" }}>
                L&apos;elenco delle pubblicazioni verrà inserito dallo studio tramite il pannello amministrativo, con titolo, autori, rivista, anno e collegamento alla fonte.
              </p>
            </div>
          ) : (
            pubs.map((p) => (
              <article key={p.id} className="card reveal" style={{ padding: 24, display: "grid", gap: 8 }}>
                <span className="pill pill-navy">
                  {p.source} · {p.year}
                </span>
                <h2 style={{ fontSize: "1.25rem" }}>{p.title}</h2>
                <p style={{ color: "var(--muted)", fontSize: "0.92rem" }}>{p.authors}</p>
                {p.abstract && <p style={{ color: "var(--ink)" }}>{p.abstract}</p>}
                {p.url && (
                  <a className="link-arrow" href={p.url} target="_blank" rel="noopener noreferrer">
                    Leggi la pubblicazione <IconExternal />
                  </a>
                )}
              </article>
            ))
          )}
        </div>
      </section>
    </>
  );
}
