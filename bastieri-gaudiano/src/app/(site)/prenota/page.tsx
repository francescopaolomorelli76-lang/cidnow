import { PageHero } from "@/components/ui";
import { IconShield, IconClock, IconPhone } from "@/components/Icons";
import { getSettings, getTreatments } from "@/lib/data";
import { pageMeta } from "@/lib/seo";
import { SITE } from "@/lib/site";
import PrenotaClient from "./PrenotaClient";

export const metadata = pageMeta({
  title: "Prenota una visita",
  description: "Richiedi online un appuntamento al Centro Polispecialistico Dentale Bastieri & Gaudiano di Matera: scegli trattamento, giorno e orario.",
  path: "/prenota",
});

export default async function Page() {
  const [treatments, settings] = await Promise.all([getTreatments(), getSettings()]);
  const t = treatments.map((x) => ({ slug: x.slug, title: x.title, short: x.short }));
  return (
    <>
      <PageHero eyebrow="Prenotazioni" title="Prenota la tua visita" lead="Invia la tua richiesta in meno di un minuto. La segreteria ti contatterà per confermare." crumbs={[{ name: "Prenota", path: "/prenota" }]} />
      <section className="section-tight">
        <div className="container grid-2 wide-left" style={{ alignItems: "start" }}>
          <div className="card" style={{ padding: "clamp(20px,3vw,36px)" }}>
            <PrenotaClient treatments={t} availability={settings.availability} />
          </div>
          <aside style={{ display: "grid", gap: 14 }} className="sticky-desk">
            {[
              { I: IconClock, t: "Conferma della segreteria", p: "Ogni richiesta viene verificata e confermata dallo studio, via email o telefono." },
              { I: IconShield, t: "Dati protetti", p: "Raccogliamo solo i dati necessari. Nessuna documentazione clinica viene richiesta online." },
              { I: IconPhone, t: `Oppure chiama lo ${SITE.phone}`, p: "Per urgenze contatta direttamente lo studio telefonicamente." },
            ].map(({ I, t: title, p }) => (
              <div key={title} className="card feature" style={{ padding: 20 }}>
                <span className="icon">
                  <I />
                </span>
                <h3 style={{ fontSize: "1.05rem" }}>{title}</h3>
                <p style={{ fontSize: "0.92rem" }}>{p}</p>
              </div>
            ))}
          </aside>
        </div>
      </section>
    </>
  );
}
