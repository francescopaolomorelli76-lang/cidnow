import Link from "next/link";
import Image from "next/image";
import Hero from "@/components/Hero";
import Media3D from "@/components/Media3D";
import Reviews from "@/components/Reviews";
import MapEmbed from "@/components/MapEmbed";
import { TreatmentCard, SectionHead, StudioPhoto } from "@/components/ui";
import { IconArrow, IconCalendar, IconCube, IconHeart, IconPhone, IconPin, IconTooth, IconUsers, TECH_ICONS } from "@/components/Icons";
import { getPosts, getSettings, getTechnologies, getTreatments } from "@/lib/data";
import { SITE, directionsLink } from "@/lib/site";
import { pageMeta } from "@/lib/seo";

export const metadata = pageMeta({
  title: `${SITE.name} | Dentista a Matera`,
  description:
    "Centro odontoiatrico a Matera dal 2008: implantologia, ortodonzia invisibile, igiene, estetica dentale, scanner intraorale e TAC 3D. Prenota la tua visita.",
  path: "/",
});

export default async function Home() {
  const [settings, treatments, posts, tech] = await Promise.all([getSettings(), getTreatments(), getPosts(), getTechnologies()]);
  const featured = treatments.slice(0, 6);
  const years = new Date().getFullYear() - SITE.foundedYear;

  return (
    <>
      <Hero videoUrl={settings.heroVideoUrl} videoMobileUrl={settings.heroVideoMobileUrl} posterUrl={settings.heroPosterUrl} />

      {/* Punti di forza */}
      <section id="scopri" className="section">
        <div className="container">
          <SectionHead center eyebrow="Perché sceglierci" title="Cura, precisione e tecnologia in un unico centro" />
          <div className="grid-3">
            {[
              { Icon: IconTooth, t: "Tecnologia avanzata", p: "Utilizziamo scanner intraorale e TAC 3D per diagnosi precise e trattamenti rapidi e sicuri." },
              { Icon: IconUsers, t: "Team di esperti", p: "Il nostro staff è sempre aggiornato per offrirti trattamenti efficaci e personalizzati." },
              { Icon: IconHeart, t: "Comfort", p: "Ambienti accoglienti e sicuri, con rigorosi protocolli di igiene per la tua tranquillità." },
            ].map(({ Icon, t, p }, i) => (
              <div key={t} className="card feature reveal" style={{ ["--d" as string]: `${i * 90}ms` }}>
                <span className="feature-num" aria-hidden>0{i + 1}</span>
                <span className="icon">
                  <Icon />
                </span>
                <h3>{t}</h3>
                <p>{p}</p>
              </div>
            ))}
          </div>
        </div>
      </section>

      {/* Il centro */}
      <section className="section band-white" aria-labelledby="centro-title">
        <div className="container grid-2 wide-left">
          <div style={{ display: "grid", gap: 20 }} className="reveal">
            <p className="eyebrow">Eccellenza odontoiatrica</p>
            <h2 id="centro-title">Il nostro centro a Matera</h2>
            <p className="lead">
              Il Centro Polispecialistico Dentale Bastieri &amp; Gaudiano è un punto di riferimento per chi cerca un dentista qualificato a Matera.
            </p>
            <p style={{ color: "var(--muted)" }}>
              Dal {SITE.foundedYear} ci dedichiamo alla salute orale dei nostri pazienti, offrendo <b style={{ color: "var(--ink)" }}>trattamenti odontoiatrici completi, personalizzati e basati su tecnologie d&apos;avanguardia</b>. Ogni piano di cura viene progettato sulle esigenze del paziente: che si tratti di una semplice seduta di igiene o di una riabilitazione complessa, il nostro team multidisciplinare lavora con un solo obiettivo — il tuo benessere.
            </p>
            <div style={{ display: "flex", flexWrap: "wrap", gap: 12 }}>
              <a href={`tel:${SITE.phoneE164}`} className="btn btn-navy">
                <IconPhone /> Contattaci ora
              </a>
              <a href={directionsLink} target="_blank" rel="noopener noreferrer" className="btn btn-ghost">
                <IconPin /> Vieni a trovarci
              </a>
            </div>
          </div>
          <div className="bento reveal" style={{ ["--d" as string]: "120ms" }}>
            <StudioPhoto name="doctor-at-work" alt="Odontoiatri al lavoro nello studio" ratio="auto" className="bento-a" />
            <StudioPhoto name="reception" alt="La reception del centro" ratio="auto" className="bento-b" />
            <div className="bento-c glass-panel stat-glow">
              <b>{years}+</b>
              <span>anni di attività a Matera</span>
            </div>
            <StudioPhoto name="room-1" alt="Uno degli studi odontoiatrici" ratio="auto" className="bento-d" />
          </div>
        </div>
      </section>

      {/* Trattamenti */}
      <section className="section" aria-labelledby="tratt-title">
        <div className="container">
          <div style={{ display: "flex", flexWrap: "wrap", alignItems: "end", justifyContent: "space-between", gap: 20 }}>
            <SectionHead eyebrow="Alcuni dei nostri punti di forza" title={<span id="tratt-title">Soluzioni complete per ogni esigenza dentale</span>} />
            <Link href="/trattamenti" className="link-arrow reveal" style={{ marginBottom: 56 }}>
              Tutti i trattamenti <IconArrow />
            </Link>
          </div>
          <div className="grid-3">
            {featured.map((t, i) => (
              <TreatmentCard key={t.slug} t={t} i={i} />
            ))}
          </div>
        </div>
      </section>

      {/* Dental 3D Experience */}
      <section className="section band-navy" aria-labelledby="dx-title" style={{ overflow: "hidden" }}>
        <div className="container grid-2">
          <div style={{ display: "grid", gap: 20 }} className="reveal">
            <p className="eyebrow">Dental 3D Experience</p>
            <h2 id="dx-title">Esplora il tuo sorriso, dente per dente</h2>
            <p className="lead">
              Ruota l&apos;arcata a 360°, seleziona ogni dente con la sua numerazione, osserva smalto, dentina, polpa e radici e guarda come funzionano impianti, faccette e allineatori.
            </p>
            <ul style={{ margin: 0, padding: 0, listStyle: "none", display: "grid", gap: 10, color: "#cbd6e6" }}>
              {["Arcata completa con numerazione FDI", "Sezione anatomica del dente", "Animazioni dimostrative dei trattamenti"].map((x) => (
                <li key={x} style={{ display: "flex", gap: 10, alignItems: "center" }}>
                  <IconCube className="w-5 h-5 text-emerald-300 flex-none" /> {x}
                </li>
              ))}
            </ul>
            <div>
              <Link href="/esplora-il-tuo-sorriso" className="btn btn-primary btn-lg">
                Avvia l&apos;esperienza 3D <IconArrow />
              </Link>
            </div>
          </div>
          <div className="reveal" style={{ ["--d" as string]: "120ms" }}>
            <Media3D variant="arch" alt="Arcata dentale tridimensionale" height="min(60vh, 520px)" dark />
          </div>
        </div>
      </section>

      {/* Comfort e risultati */}
      <section className="section" aria-labelledby="comfort-title">
        <div className="container grid-2">
          <div className="reveal" style={{ order: 2 }}>
            <div className="photo-stack">
              <StudioPhoto name="waiting-1" alt="La sala d'attesa luminosa dello studio" ratio="5 / 4" />
              <div className="glass-panel floating-chip">
                <IconHeart /> Spazi accoglienti e sicuri
              </div>
            </div>
          </div>
          <div style={{ display: "grid", gap: 18 }} className="reveal">
            <p className="eyebrow">Il nostro obiettivo sei tu</p>
            <h2 id="comfort-title">Comfort e risultati</h2>
            <p className="lead">Tutto ruota attorno a te al Centro Polispecialistico Dentale Bastieri &amp; Gaudiano di Matera.</p>
            <p style={{ color: "var(--muted)" }}>
              Il tuo comfort è essenziale: spazi rilassanti, misure igieniche impeccabili e la massima attenzione nel spiegarti ogni fase del percorso di cura, perché tu possa affrontarlo con serenità.
            </p>
            <div>
              <Link href="/prenota" className="btn btn-primary">
                <IconCalendar /> Prenota la tua visita
              </Link>
            </div>
          </div>
        </div>
      </section>

      {/* Galleria in movimento */}
      <section className="marquee-wrap" aria-label="Gli ambienti dello studio">
        <div className="marquee">
          {[0, 1].map((k) => (
            <div className="marquee-track" key={k} aria-hidden={k === 1}>
              {[
                ["team", "Il team"],
                ["room-3", "Studio con diagnostica"],
                ["work-2", "Trattamento in corso"],
                ["waiting-2", "Sala d'attesa"],
                ["hygiene", "Igiene orale"],
                ["room-2", "Studio odontoiatrico"],
                ["hallway", "Spazi comuni"],
                ["work-3", "Il team al lavoro"],
              ].map(([n, l]) => (
                <StudioPhoto key={n} name={n} alt={k === 1 ? "" : l} ratio="4 / 3" className="marquee-item" />
              ))}
            </div>
          ))}
        </div>
        <div className="container" style={{ display: "flex", justifyContent: "center", marginTop: 28 }}>
          <Link href="/tour-virtuale" className="btn btn-glass-light">
            Entra nel tour virtuale <IconArrow />
          </Link>
        </div>
      </section>

      {/* Tecnologie */}
      <section className="section-tight band-white">
        <div className="container">
          <SectionHead eyebrow="Tecnologie" title="Diagnosi digitale, cure più precise" />
          <div className="grid-4">
            {tech.map((t, i) => {
              const Icon = TECH_ICONS[t.icon] ?? IconCube;
              return (
                <div key={t.id} className="card feature reveal" style={{ ["--d" as string]: `${i * 80}ms` }}>
                  <span className="icon">
                    <Icon />
                  </span>
                  <h3>{t.title}</h3>
                  <p>{t.text}</p>
                </div>
              );
            })}
          </div>
        </div>
      </section>

      {/* Recensioni */}
      <section className="section" aria-labelledby="rev-title">
        <div className="container">
          <SectionHead eyebrow="La parola dei nostri pazienti" title={<span id="rev-title">Le nostre recensioni</span>} />
          <div className="reveal">
            <Reviews googleUrl={settings.googleReviewsUrl} />
          </div>
        </div>
      </section>

      {/* Blog */}
      <section className="section band-white" aria-labelledby="blog-title">
        <div className="container">
          <div style={{ display: "flex", flexWrap: "wrap", alignItems: "end", justifyContent: "space-between", gap: 20 }}>
            <SectionHead eyebrow="Il nostro blog" title={<span id="blog-title">Consigli e approfondimenti per il tuo sorriso</span>} />
            <Link href="/blog" className="link-arrow reveal" style={{ marginBottom: 56 }}>
              Tutti gli articoli <IconArrow />
            </Link>
          </div>
          <div className="grid-3">
            {posts.slice(0, 3).map((p, i) => (
              <Link key={p.slug} href={`/blog/${p.slug}`} className="card card-hover t-card reveal" style={{ ["--d" as string]: `${i * 80}ms` }}>
                <div className="t-media">
                  <Image src={`/images/3d/${p.model}.webp`} alt="" fill sizes="(max-width: 700px) 100vw, 400px" />
                  <span className="pill t-cat">{p.category}</span>
                </div>
                <div className="t-body">
                  <h3>{p.title}</h3>
                  <p>{p.excerpt}</p>
                </div>
              </Link>
            ))}
          </div>
        </div>
      </section>

      {/* Contatti */}
      <section className="section band-navy" aria-labelledby="dove-title">
        <div className="container grid-2">
          <div style={{ display: "grid", gap: 18 }} className="reveal">
            <p className="eyebrow">Contatti</p>
            <h2 id="dove-title">Dove ci troviamo</h2>
            <p className="lead">
              {SITE.address.street}, {SITE.address.postalCode} {SITE.address.city} {SITE.address.province}
            </p>
            <p style={{ color: "#b8c6da" }}>La tua soddisfazione è il nostro obiettivo. Vieni a trovarci e vivi un&apos;esperienza odontoiatrica di eccellenza.</p>
            <div style={{ display: "flex", flexWrap: "wrap", gap: 12 }}>
              <a href={`tel:${SITE.phoneE164}`} className="btn btn-primary">
                <IconPhone /> {SITE.phone}
              </a>
              <a href={directionsLink} target="_blank" rel="noopener noreferrer" className="btn btn-glass">
                <IconPin /> Indicazioni stradali
              </a>
            </div>
          </div>
          <div className="reveal">
            <MapEmbed />
          </div>
        </div>
      </section>
    </>
  );
}
