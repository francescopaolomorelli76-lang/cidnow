import Link from "next/link";
import Image from "next/image";
import { notFound } from "next/navigation";
import { Markdown, PageHero, ReviewNotice, headingsOf } from "@/components/ui";
import { IconArrow, IconCalendar } from "@/components/Icons";
import { getPost, getPosts, getTreatments } from "@/lib/data";
import { DEFAULT_POSTS } from "@/lib/posts";
import { JsonLd, pageMeta } from "@/lib/seo";
import { SITE } from "@/lib/site";
import ShareButtons from "./ShareButtons";

export function generateStaticParams() {
  return DEFAULT_POSTS.map((p) => ({ slug: p.slug }));
}

export async function generateMetadata({ params }: { params: Promise<{ slug: string }> }) {
  const p = await getPost((await params).slug);
  if (!p) return {};
  return pageMeta({ title: p.title, description: p.excerpt, path: `/blog/${p.slug}`, image: `/images/3d/${p.model}.webp`, type: "article" });
}

const fmt = (d: string) => new Date(d).toLocaleDateString("it-IT", { day: "numeric", month: "long", year: "numeric" });

export default async function Page({ params }: { params: Promise<{ slug: string }> }) {
  const { slug } = await params;
  const post = await getPost(slug);
  if (!post) notFound();
  const [all, treatments] = await Promise.all([getPosts(), getTreatments()]);
  const related = all.filter((p) => p.slug !== post.slug).slice(0, 3);
  const treatment = treatments.find((t) => t.relatedPosts?.includes(post.slug) || t.model === post.model);
  const toc = headingsOf(post.body);
  const url = `${SITE.url}/blog/${post.slug}`;
  const article = {
    "@context": "https://schema.org",
    "@type": "MedicalWebPage",
    headline: post.title,
    description: post.excerpt,
    datePublished: post.publishedAt,
    dateModified: post.updatedAt,
    author: { "@type": "Organization", name: post.author },
    publisher: { "@id": `${SITE.url}/#dentist` },
    image: `${SITE.url}/images/3d/${post.model}.webp`,
    mainEntityOfPage: url,
    inLanguage: "it-IT",
  };

  return (
    <>
      <script type="application/ld+json" dangerouslySetInnerHTML={JsonLd({ data: article })} />
      <PageHero
        eyebrow={post.category}
        title={post.title}
        lead={post.excerpt}
        crumbs={[
          { name: "Blog", path: "/blog" },
          { name: post.title, path: `/blog/${post.slug}` },
        ]}
      >
        <p style={{ fontSize: "0.9rem", color: "#9fb0c8" }}>
          {post.author} · Pubblicato il {fmt(post.publishedAt)} · Aggiornato il {fmt(post.updatedAt)}
        </p>
      </PageHero>
      <section className="section-tight">
        <div className="container" style={{ display: "grid", gap: 40, gridTemplateColumns: "minmax(0,1fr)" }}>
          <div className="canvas-box reveal" style={{ position: "relative", aspectRatio: "16 / 8", maxHeight: 480 }}>
            <Image src={`/images/3d/${post.model}.webp`} alt={`Illustrazione 3D: ${post.category}`} fill sizes="(max-width: 1240px) 100vw, 1240px" style={{ objectFit: "cover" }} priority />
          </div>
          <div className="blog-layout">
            <aside className="blog-aside">
              {toc.length > 0 && (
                <nav className="toc" aria-label="Indice dell'articolo">
                  <b style={{ color: "var(--navy)" }}>Indice</b>
                  {toc.map((h) => (
                    <a key={h.id} href={`#${h.id}`}>
                      {h.title}
                    </a>
                  ))}
                </nav>
              )}
              <ShareButtons url={url} title={post.title} />
            </aside>
            <article style={{ display: "grid", gap: 24 }}>
              {!post.reviewed && <ReviewNotice />}
              <Markdown text={post.body} />
              {post.references.length > 0 && (
                <div className="card" style={{ padding: 20 }}>
                  <h2 style={{ fontSize: "1.05rem", marginBottom: 8 }}>Riferimenti</h2>
                  <ul style={{ margin: 0, paddingLeft: 18, color: "var(--muted)", fontSize: "0.9rem" }}>
                    {post.references.map((r) => (
                      <li key={r}>{r}</li>
                    ))}
                  </ul>
                </div>
              )}
              <div className="card" style={{ padding: 24, display: "flex", flexWrap: "wrap", gap: 14, alignItems: "center", justifyContent: "space-between" }}>
                <div>
                  <h3>Hai dubbi su questo argomento?</h3>
                  <p style={{ color: "var(--muted)" }}>Solo una visita permette di valutare la tua situazione.</p>
                </div>
                <div style={{ display: "flex", gap: 10, flexWrap: "wrap" }}>
                  {treatment && (
                    <Link href={`/trattamenti/${treatment.slug}`} className="btn btn-ghost">
                      {treatment.title}
                    </Link>
                  )}
                  <Link href="/prenota" className="btn btn-primary">
                    <IconCalendar /> Prenota
                  </Link>
                </div>
              </div>
            </article>
          </div>
        </div>
      </section>
      <section className="section-tight band-white">
        <div className="container" style={{ display: "grid", gap: 20 }}>
          <h2 style={{ fontSize: "clamp(1.4rem,2.4vw,1.9rem)" }}>Articoli correlati</h2>
          <div className="grid-3">
            {related.map((p) => (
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
    </>
  );
}
