import Link from "next/link";
import ContactForm from "@/components/ContactForm";
import MapEmbed from "@/components/MapEmbed";
import { PageHero } from "@/components/ui";
import { IconCalendar, IconClock, IconFacebook, IconInstagram, IconMail, IconPhone, IconPin, IconTiktok, IconWhatsApp } from "@/components/Icons";
import { getSettings } from "@/lib/data";
import { SITE, directionsLink, whatsappLink } from "@/lib/site";
import { pageMeta } from "@/lib/seo";

export const metadata = pageMeta({
  title: "Contatti e orari — Dentista a Matera",
  description: `Centro Bastieri & Gaudiano, ${SITE.address.street}, Matera. Telefono ${SITE.phone}. Orari, mappa, indicazioni stradali e modulo di contatto.`,
  path: "/contatti",
});

export default async function Page() {
  const s = await getSettings();
  const wa = whatsappLink(s.whatsapp);
  const socials = [
    { href: s.facebook, label: "Facebook", Icon: IconFacebook },
    { href: s.instagram, label: "Instagram", Icon: IconInstagram },
    { href: s.tiktok, label: "TikTok", Icon: IconTiktok },
  ].filter((x) => x.href);
  const rows = [
    { Icon: IconPin, label: "Indirizzo", value: `${SITE.address.street}, ${SITE.address.postalCode} ${SITE.address.city} ${SITE.address.province}`, href: directionsLink, ext: true },
    { Icon: IconPhone, label: "Telefono", value: SITE.phone, href: `tel:${SITE.phoneE164}` },
    { Icon: IconMail, label: "Email", value: SITE.email, href: `mailto:${SITE.email}` },
    ...(wa ? [{ Icon: IconWhatsApp, label: "WhatsApp", value: "Scrivici su WhatsApp", href: wa, ext: true }] : []),
  ];
  return (
    <>
      <PageHero eyebrow="Contatti" title="Dove ci troviamo" lead="Per informazioni contattaci attraverso i nostri canali ufficiali: la tua soddisfazione è il nostro obiettivo." crumbs={[{ name: "Contatti", path: "/contatti" }]}>
        <div style={{ display: "flex", flexWrap: "wrap", gap: 12 }}>
          <a href={`tel:${SITE.phoneE164}`} className="btn btn-primary">
            <IconPhone /> Chiama ora
          </a>
          <Link href="/prenota" className="btn btn-glass">
            <IconCalendar /> Prenota una visita
          </Link>
        </div>
      </PageHero>
      <section className="section-tight">
        <div className="container grid-2" style={{ alignItems: "start" }}>
          <div style={{ display: "grid", gap: 16 }}>
            {rows.map(({ Icon, label, value, href, ext }) => (
              <a key={label} href={href} target={ext ? "_blank" : undefined} rel={ext ? "noopener noreferrer" : undefined} className="card card-hover reveal" style={{ padding: 20, display: "flex", gap: 16, alignItems: "center", textDecoration: "none" }}>
                <span className="feature" style={{ padding: 0 }}>
                  <span className="icon">
                    <Icon />
                  </span>
                </span>
                <span style={{ display: "grid" }}>
                  <small style={{ color: "var(--muted)" }}>{label}</small>
                  <b style={{ color: "var(--navy)", fontSize: "1.05rem" }}>{value}</b>
                </span>
              </a>
            ))}
            <div className="card reveal" style={{ padding: 22 }}>
              <h2 style={{ fontSize: "1.2rem", display: "flex", alignItems: "center", gap: 8, marginBottom: 12 }}>
                <IconClock className="w-5 h-5" /> Orari di apertura
              </h2>
              <table style={{ width: "100%", borderCollapse: "collapse", fontSize: "0.95rem" }}>
                <tbody>
                  {s.hours.map((h) => (
                    <tr key={h.day} style={{ borderBottom: "1px solid var(--line)" }}>
                      <td style={{ padding: "8px 0" }}>{h.day}</td>
                      <td style={{ padding: "8px 0", textAlign: "right", fontWeight: 600, color: h.open ? "var(--navy)" : "var(--muted)", whiteSpace: "nowrap" }}>{h.open ? h.slots || "su appuntamento" : "Chiuso"}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
              {s.hoursNote && <p style={{ marginTop: 10, fontSize: "0.85rem", color: "var(--muted)" }}>{s.hoursNote}</p>}
            </div>
            {socials.length > 0 && (
              <div style={{ display: "flex", gap: 10 }}>
                {socials.map(({ href, label, Icon }) => (
                  <a key={label} href={href} className="btn btn-ghost btn-sm" target="_blank" rel="noopener noreferrer">
                    <Icon /> {label}
                  </a>
                ))}
              </div>
            )}
          </div>
          <div className="reveal" style={{ display: "grid", gap: 16 }}>
            <MapEmbed height={420} />
            <a className="btn btn-navy" href={directionsLink} target="_blank" rel="noopener noreferrer">
              <IconPin /> Calcola il percorso fino allo studio
            </a>
          </div>
        </div>
      </section>
      <section className="section-tight band-white">
        <div className="container" style={{ maxWidth: 820, display: "grid", gap: 20 }}>
          <h2>Scrivici</h2>
          <ContactForm />
        </div>
      </section>
    </>
  );
}
