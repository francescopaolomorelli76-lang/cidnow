import { PageHero } from "@/components/ui";
import { getFaq, getTreatments } from "@/lib/data";
import { faqJsonLd, JsonLd, pageMeta } from "@/lib/seo";

export const metadata = pageMeta({
  title: "Domande frequenti",
  description: "Risposte alle domande più frequenti su prenotazioni, trattamenti, privacy e urgenze al Centro Bastieri & Gaudiano di Matera.",
  path: "/faq",
});

export default async function Page() {
  const [faq, treatments] = await Promise.all([getFaq(), getTreatments()]);
  const groups = Array.from(new Set(faq.map((f) => f.category)));
  const tFaq = treatments.flatMap((t) => t.faqs.map((f) => ({ ...f, t: t.title, slug: t.slug })));
  return (
    <>
      <script type="application/ld+json" dangerouslySetInnerHTML={JsonLd({ data: faqJsonLd(faq) })} />
      <PageHero eyebrow="FAQ" title="Domande frequenti" lead="Le risposte alle domande che ci vengono rivolte più spesso." crumbs={[{ name: "FAQ", path: "/faq" }]} />
      <section className="section-tight">
        <div className="container" style={{ display: "grid", gap: 48, maxWidth: 880 }}>
          {groups.map((g) => (
            <div key={g} className="reveal">
              <h2 style={{ fontSize: "1.5rem", marginBottom: 6 }}>{g}</h2>
              {faq
                .filter((f) => f.category === g)
                .map((f) => (
                  <details key={f.id} className="faq">
                    <summary>{f.q}</summary>
                    <p className="faq-a">{f.a}</p>
                  </details>
                ))}
            </div>
          ))}
          <div className="reveal">
            <h2 style={{ fontSize: "1.5rem", marginBottom: 6 }}>Sui trattamenti</h2>
            {tFaq.map((f) => (
              <details key={f.slug + f.q} className="faq">
                <summary>{f.q}</summary>
                <div className="faq-a">
                  <p>{f.a}</p>
                  <a className="link-arrow" href={`/trattamenti/${f.slug}`} style={{ marginTop: 8 }}>
                    {f.t}
                  </a>
                </div>
              </details>
            ))}
          </div>
        </div>
      </section>
    </>
  );
}
