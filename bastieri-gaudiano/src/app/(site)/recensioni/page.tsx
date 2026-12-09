import Link from "next/link";
import Reviews from "@/components/Reviews";
import { PageHero } from "@/components/ui";
import { getSettings } from "@/lib/data";
import { pageMeta } from "@/lib/seo";

export const metadata = pageMeta({
  title: "Recensioni dei pazienti",
  description: "Le recensioni Google dei pazienti del Centro Polispecialistico Dentale Bastieri & Gaudiano di Matera.",
  path: "/recensioni",
});

export default async function Page() {
  const settings = await getSettings();
  return (
    <>
      <PageHero eyebrow="La parola dei nostri pazienti" title="Le nostre recensioni" lead="Mostriamo esclusivamente recensioni autentiche pubblicate su Google, tramite gli strumenti ufficiali." crumbs={[{ name: "Recensioni", path: "/recensioni" }]} />
      <section className="section">
        <div className="container" style={{ display: "grid", gap: 24 }}>
          <Reviews googleUrl={settings.googleReviewsUrl} />
          <div className="card" style={{ padding: 24, display: "flex", flexWrap: "wrap", gap: 14, justifyContent: "space-between", alignItems: "center" }}>
            <div>
              <h2 style={{ fontSize: "1.2rem" }}>Sei già nostro paziente?</h2>
              <p style={{ color: "var(--muted)" }}>Racconta la tua esperienza: il tuo parere ci aiuta a migliorare.</p>
            </div>
            <Link href="/contatti" className="btn btn-navy">
              Scrivici
            </Link>
          </div>
        </div>
      </section>
    </>
  );
}
