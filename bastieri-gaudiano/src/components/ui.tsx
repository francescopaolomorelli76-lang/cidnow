import Link from "next/link";
import Image from "next/image";
import type { Treatment } from "@/lib/treatments";
import { IconArrow } from "./Icons";
import { breadcrumbJsonLd, JsonLd } from "@/lib/seo";

export function PageHero({
  eyebrow,
  title,
  lead,
  crumbs = [],
  children,
}: {
  eyebrow?: string;
  title: React.ReactNode;
  lead?: React.ReactNode;
  crumbs?: { name: string; path: string }[];
  children?: React.ReactNode;
}) {
  const all = [{ name: "Home", path: "/" }, ...crumbs];
  return (
    <section className="page-hero band-navy">
      <script type="application/ld+json" dangerouslySetInnerHTML={JsonLd({ data: breadcrumbJsonLd(all) })} />
      <div className="container">
        <nav className="crumbs rise" aria-label="Percorso">
          {all.map((c, i) => (
            <span key={c.path}>
              {i < all.length - 1 ? <Link href={c.path}>{c.name}</Link> : <span aria-current="page">{c.name}</span>}
              {i < all.length - 1 && <span aria-hidden> / </span>}
            </span>
          ))}
        </nav>
        {eyebrow && (
          <p className="eyebrow rise" style={{ ["--d" as string]: "60ms" }}>
            {eyebrow}
          </p>
        )}
        <h1 className="rise" style={{ ["--d" as string]: "120ms", maxWidth: "18ch" }}>
          {title}
        </h1>
        {lead && (
          <p className="lead rise" style={{ ["--d" as string]: "200ms" }}>
            {lead}
          </p>
        )}
        {children && (
          <div className="rise" style={{ ["--d" as string]: "280ms" }}>
            {children}
          </div>
        )}
      </div>
    </section>
  );
}

export function TreatmentCard({ t, i = 0 }: { t: Treatment; i?: number }) {
  return (
    <Link href={`/trattamenti/${t.slug}`} className="card card-hover t-card reveal" style={{ ["--d" as string]: `${(i % 3) * 80}ms` }}>
      <div className="t-media">
        <Image src={`/images/3d/${t.model}.webp`} alt={`Illustrazione 3D: ${t.title}`} fill sizes="(max-width: 700px) 100vw, 400px" />
        <span className="pill t-cat">{t.category}</span>
      </div>
      <div className="t-body">
        <h3>{t.title}</h3>
        <p>{t.short}</p>
        <span className="link-arrow t-more">
          Scopri il trattamento <IconArrow />
        </span>
      </div>
    </Link>
  );
}

/** Segnaposto elegante per le fotografie autentiche dello studio ancora da fornire. */
export function PhotoPlaceholder({ label, ratio = "4 / 3", className = "" }: { label: string; ratio?: string; className?: string }) {
  return (
    <div className={`ph ${className}`} style={{ aspectRatio: ratio }} role="img" aria-label={label}>
      <span>{label}</span>
    </div>
  );
}

export function SectionHead({ eyebrow, title, lead, center = false }: { eyebrow?: string; title: React.ReactNode; lead?: React.ReactNode; center?: boolean }) {
  return (
    <div className={`section-head reveal${center ? " center" : ""}`}>
      {eyebrow && <p className="eyebrow">{eyebrow}</p>}
      <h2>{title}</h2>
      {lead && <p className="lead">{lead}</p>}
    </div>
  );
}

export function ReviewNotice() {
  return (
    <p className="notice" role="note">
      Contenuto informativo in attesa di revisione e approvazione da parte dei professionisti dello studio.
    </p>
  );
}

/** Markdown semplificato: ## h2, ### h3, - elenco, 1. elenco numerato, paragrafi. */
export function Markdown({ text }: { text: string }) {
  const blocks: React.ReactNode[] = [];
  const lines = text.split("\n");
  let list: { ordered: boolean; items: string[] } | null = null;
  const flush = () => {
    if (!list) return;
    const Tag = list.ordered ? "ol" : "ul";
    blocks.push(
      <Tag key={blocks.length}>
        {list.items.map((it, i) => (
          <li key={i}>{it}</li>
        ))}
      </Tag>,
    );
    list = null;
  };
  for (const raw of lines) {
    const line = raw.trim();
    if (!line) {
      flush();
      continue;
    }
    if (line.startsWith("### ")) {
      flush();
      blocks.push(<h3 key={blocks.length}>{line.slice(4)}</h3>);
    } else if (line.startsWith("## ")) {
      flush();
      const t = line.slice(3);
      blocks.push(
        <h2 key={blocks.length} id={slugify(t)}>
          {t}
        </h2>,
      );
    } else if (/^- /.test(line)) {
      if (!list || list.ordered) {
        flush();
        list = { ordered: false, items: [] };
      }
      list.items.push(line.slice(2));
    } else if (/^\d+\. /.test(line)) {
      if (!list || !list.ordered) {
        flush();
        list = { ordered: true, items: [] };
      }
      list.items.push(line.replace(/^\d+\. /, ""));
    } else {
      flush();
      blocks.push(<p key={blocks.length}>{line}</p>);
    }
  }
  flush();
  return <div className="prose">{blocks}</div>;
}

export function slugify(s: string) {
  return s
    .toLowerCase()
    .normalize("NFD")
    .replace(/[̀-ͯ]/g, "")
    .replace(/[^a-z0-9]+/g, "-")
    .replace(/(^-|-$)/g, "");
}

export function headingsOf(md: string) {
  return md
    .split("\n")
    .filter((l) => l.trim().startsWith("## "))
    .map((l) => {
      const t = l.trim().slice(3);
      return { id: slugify(t), title: t };
    });
}

/**
 * Fotografia autentica dello studio (file in /public/images/studio, versione grande + "-sm").
 * Cornice in vetro con leggero zoom al passaggio del mouse.
 */
export function StudioPhoto({ name, alt, ratio = "4 / 3", className = "", priority = false, pos }: { name: string; alt: string; ratio?: string; className?: string; priority?: boolean; pos?: string }) {
  const base = `/images/studio/${name}`;
  return (
    <figure className={`photo ${className}`} style={{ aspectRatio: ratio }}>
      {/* eslint-disable-next-line @next/next/no-img-element */}
      <img
        src={`${base}.webp`}
        srcSet={`${base}-sm.webp 800w, ${base}.webp 1600w`}
        sizes="(max-width: 700px) 100vw, 50vw"
        alt={alt}
        loading={priority ? "eager" : "lazy"}
        decoding="async"
        style={pos ? { objectPosition: pos } : undefined}
      />
    </figure>
  );
}
