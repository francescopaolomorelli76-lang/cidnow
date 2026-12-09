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
        lead="Muoviti tra gli ambienti con le immagini panoramiche a 360°: trascina per guardarti intorno e tocca i punti interattivi per spostarti."
        crumbs={[{ name: "Tour virtuale", path: "/tour-virtuale" }]}
      />
      <section className="section-tight">
        <div className="container" style={{ display: "grid", gap: 16 }}>
          <TourLoader rooms={rooms} />
          <p className="notice">Anteprima con panorami segnaposto: nella versione definitiva saranno utilizzate esclusivamente fotografie 360° autentiche dello studio, caricabili dal pannello amministrativo.</p>
        </div>
      </section>
    </>
  );
}
