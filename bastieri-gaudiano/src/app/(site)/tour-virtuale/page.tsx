import { PageHero } from "@/components/ui";
import { getTour } from "@/lib/data";
import { pageMeta } from "@/lib/seo";
import TourLoader from "./TourLoader";

export const metadata = pageMeta({
  title: "Tour virtuale del centro",
  description: "Visita virtualmente reception, sala d'attesa, studi odontoiatrici, sala operativa e ambienti diagnostici del Centro Bastieri & Gaudiano.",
  path: "/tour-virtuale",
});

export default async function Page() {
  const rooms = await getTour();
  return (
    <>
      <PageHero
        eyebrow="Tour virtuale"
        title="Entra nel centro, ovunque tu sia"
        lead="Scopri gli ambienti del centro con fotografie e video autentici: tocca i punti interattivi per spostarti da una sala all'altra."
        crumbs={[{ name: "Tour virtuale", path: "/tour-virtuale" }]}
      />
      <section className="section-tight">
        <div className="container" style={{ display: "grid", gap: 16 }}>
          <TourLoader rooms={rooms} />
          <p className="notice">Le foto degli ambienti sono quelle originali dello studio. Quando saranno disponibili le panoramiche 360° autentiche, basterà caricarle dal pannello per attivare la visione a 360°.</p>
        </div>
      </section>
    </>
  );
}
