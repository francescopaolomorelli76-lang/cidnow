import Link from "next/link";
import { notFound } from "next/navigation";
import Media3D from "@/components/Media3D";
import { PageHero, ReviewNotice, TreatmentCard } from "@/components/ui";
import { IconArrow, IconCalendar, IconPhone } from "@/components/Icons";
import { getPosts, getTreatment, getTreatments } from "@/lib/data";
import { DEFAULT_TREATMENTS } from "@/lib/treatments";
import { faqJsonLd, JsonLd, pageMeta } from "@/lib/seo";
import { SITE } from "@/lib/site";

export function generateStaticParams() {
  return DEFAULT_TREATMENTS.map((t) => ({ slug: t.slug }));
}

export async function generateMetadata({ params }: { params: Promise<{ slug: string }> }) {
  const t = await getTreatment((await params).slug);
  if (!t) return {};
  return pageMeta({ title: t.seoTitle, description: t.seoDescription, path: `/trattamenti/${t.slug}`, image: `/images/3d/${t.model}.webp` });
}

export default async function Page({ params }: { params: Promise<{ slug: string }> }) {
  const { slug } = await params;
  const t = await getTreatment(slug);
  if (!t) notFound();
  const [all, posts] = await Promise.all([getTreatments(), getPosts()]);
  const related = all.filter((x) => x.slug !== t.slug && x.category === t.category).slice(0, 3);
  const others = related.length ? related : all.filter((x) => x.slug !== t.slug).slice(0, 3);
  const relPosts = posts.filter((p) => t.relatedPosts?.includes(p.slug) || p.model === t.model).slice(0, 3);
  const service = {
    "@context": "https://schema.org",
    "@type": "MedicalProcedure",
    name: t.title,
    description: t.short,
    url: `${SITE.url}/trattamenti/${t.slug}`,
    howPerformed: t.phases.map((p) => p.title).join(", "),
    provider: { "@id": `${SITE.url}/#dentist` },
  };

  return (
    <>
      <script type="application/ld+json" dangerouslySetInnerHTML={JsonLd({ data: service })} />
      {t.faqs.length > 0 && <script type="application/ld+json" dangerouslySetInnerHTML={JsonLd({ data: faqJsonLd(t.faqs) })} />}
      <PageHero
        eyebrow={t.category}
        title={t.title}
        lead={t.short}
        crumbs={[
          { name: "Trattamenti", path: "/trattamenti" },
          { name: t.title, path: `/trattamenti/${t.slug}` },
        ]}
      >
        <div style={{ display: "flex", flexWrap: "wrap", gap: 12 }}>
          <Link href={`/prenota?trattamento=${t.slug}`} className="btn btn-primary">
            <IconCalendar /> Prenota una visita
          </Link>
          <a href={`tel:${SITE.phoneE164}`} className="btn btn-glass">
            <IconPhone /> {SITE.phone}
          </a>
        </div>
      </PageHero>

      <section className="section-tight">
        <div className="container grid-2" style={{ alignItems: "start" }}>
          <div className="reveal sticky-desk">
            <Media3D variant={t.model} alt={`Modello 3D illustrativo: ${t.title}`} height="min(64vh, 560px)" />
            <p style={{ fontSize: "0.8rem", color: "var(--muted)", marginTop: 10 }}>Modello tridimensionale schematico a scopo illustrativo.</p>
          </div>
          <div style={{ display: "grid", gap: 36 }}>
            {!t.reviewed && <ReviewNotice />}
            <div className="reveal" style={{ display: "grid", gap: 14 }}>
              <h2 style={{ fontSize: "clamp(1.5rem,2.4vw,2rem)" }}>Di cosa si tratta</h2>
              <p className="lead" style={{ color: "var(--ink)" }}>
                {t.intro}
              </p>
            </div>
            <div className="reveal" style={{ display: "grid", gap: 14 }}>
              <h2 style={{ fontSize: "clamp(1.5rem,2.4vw,2rem)" }}>Quando può essere indicato</h2>
              <ul style={{ margin: 0, paddingLeft: 20, display: "grid", gap: 8, color: "var(--ink)" }}>
                {t.indications.map((x) => (
                  <li key={x}>{x}</li>
                ))}
              </ul>
              <p style={{ fontSize: "0.88rem", color: "var(--muted)" }}>Indicazioni di carattere generale: l&apos;indicazione al trattamento è stabilita dal professionista dopo la visita.</p>
            </div>
            <div className="reveal" style={{ display: "grid", gap: 16 }}>
              <h2 style={{ fontSize: "clamp(1.5rem,2.4vw,2rem)" }}>Le fasi del trattamento</h2>
              <div className="steps">
                {t.phases.map((p) => (
                  <div key={p.title} className="step">
                    <h3>{p.title}</h3>
                    <p>{p.text}</p>
                  </div>
                ))}
              </div>
            </div>
            {t.faqs.length > 0 && (
              <div className="reveal">
                <h2 style={{ fontSize: "clamp(1.5rem,2.4vw,2rem)", marginBottom: 8 }}>Domande frequenti</h2>
                {t.faqs.map((f) => (
                  <details key={f.q} className="faq">
                    <summary>{f.q}</summary>
                    <p className="faq-a">{f.a}</p>
                  </details>
                ))}
              </div>
            )}
            <div className="card reveal" style={{ padding: 24, display: "grid", gap: 12, background: "linear-gradient(135deg,#0a1d3c,#12305e)", color: "#dbe5f3", border: 0 }}>
              <h3 style={{ color: "#fff" }}>Vuoi saperne di più?</h3>
              <p>Prenota una visita: ti spiegheremo con chiarezza possibilità, tempi e alternative.</p>
              <div style={{ display: "flex", flexWrap: "wrap", gap: 10 }}>
                <Link href={`/prenota?trattamento=${t.slug}`} className="btn btn-primary">
                  <IconCalendar /> Prenota
                </Link>
                <Link href="/esplora-il-tuo-sorriso" className="btn btn-glass">
                  Dental 3D Experience <IconArrow />
                </Link>
              </div>
            </div>
          </div>
        </div>
      </section>

      {relPosts.length > 0 && (
        <section className="section-tight band-white">
          <div className="container" style={{ display: "grid", gap: 20 }}>
            <h2 style={{ fontSize: "clamp(1.4rem,2.4vw,1.9rem)" }}>Approfondimenti dal blog</h2>
            <div className="grid-3">
              {relPosts.map((p) => (
                <Link key={p.slug} href={`/blog/${p.slug}`} className="card card-hover" style={{ padding: 22, textDecoration: "none", display: "grid", gap: 8 }}>
                  <span className="pill">{p.category}</span>
                  <h3>{p.title}</h3>
                  <span className="link-arrow">
                    Leggi <IconArrow />
                  </span>
                </Link>
              ))}
            </div>
          </div>
        </section>
      )}

      <section className="section-tight">
        <div className="container" style={{ display: "grid", gap: 20 }}>
          <h2 style={{ fontSize: "clamp(1.4rem,2.4vw,1.9rem)" }}>Altri trattamenti</h2>
          <div className="grid-3">
            {others.map((x, i) => (
              <TreatmentCard key={x.slug} t={x} i={i} />
            ))}
          </div>
        </div>
      </section>
    </>
  );
}
