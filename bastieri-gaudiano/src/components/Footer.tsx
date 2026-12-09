import Link from "next/link";
import { SITE, NAV, mapsLink } from "@/lib/site";
import type { Settings } from "@/lib/content";
import { LogoMark } from "./Logo";
import { IconFacebook, IconInstagram, IconMail, IconPhone, IconPin, IconTiktok } from "./Icons";
import CookieSettingsLink from "./CookieSettingsLink";

export default function Footer({ settings }: { settings: Settings }) {
  const socials = [
    { href: settings.facebook, label: "Facebook", Icon: IconFacebook },
    { href: settings.instagram, label: "Instagram", Icon: IconInstagram },
    { href: settings.tiktok, label: "TikTok", Icon: IconTiktok },
  ].filter((s) => s.href);
  return (
    <footer className="site-footer">
      <div className="container">
        <div className="footer-grid">
          <div style={{ display: "grid", gap: 16, alignContent: "start" }}>
            <Link href="/" className="brand" style={{ color: "#fff" }}>
              <LogoMark />
              <span className="brand-text">
                <b>Bastieri &amp; Gaudiano</b>
                <small>Centro Polispecialistico Dentale</small>
              </span>
            </Link>
            <p>{SITE.tagline}. A Matera dal {SITE.foundedYear}.</p>
            {socials.length > 0 && (
              <div className="socials">
                {socials.map(({ href, label, Icon }) => (
                  <a key={label} href={href} target="_blank" rel="noopener noreferrer" aria-label={label}>
                    <Icon />
                  </a>
                ))}
              </div>
            )}
          </div>
          <div>
            <h3>Contatti</h3>
            <ul className="footer-list">
              <li>
                <a href={mapsLink} target="_blank" rel="noopener noreferrer" style={{ display: "flex", gap: 8 }}>
                  <IconPin className="w-4 h-4 mt-1 flex-none" />
                  {SITE.address.street}, {SITE.address.postalCode} {SITE.address.city} {SITE.address.province}
                </a>
              </li>
              <li>
                <a href={`tel:${SITE.phoneE164}`} style={{ display: "flex", gap: 8 }}>
                  <IconPhone className="w-4 h-4 mt-1 flex-none" />
                  {SITE.phone}
                </a>
              </li>
              <li>
                <a href={`mailto:${SITE.email}`} style={{ display: "flex", gap: 8 }}>
                  <IconMail className="w-4 h-4 mt-1 flex-none" />
                  {SITE.email}
                </a>
              </li>
            </ul>
          </div>
          <div>
            <h3>Orari</h3>
            <ul className="footer-list">
              {settings.hours.map((h) => (
                <li key={h.day} style={{ display: "flex", justifyContent: "space-between", gap: 12 }}>
                  <span>{h.day}</span>
                  <span style={{ color: "#dbe5f3", whiteSpace: "nowrap" }}>{h.open ? h.slots || "su appuntamento" : "Chiuso"}</span>
                </li>
              ))}
            </ul>
            {settings.hoursNote && <p style={{ marginTop: 10, fontSize: "0.82rem" }}>{settings.hoursNote}</p>}
          </div>
          <div>
            <h3>Il sito</h3>
            <ul className="footer-list" style={{ gridTemplateColumns: "1fr 1fr", columnGap: 16 }}>
              {NAV.slice(1).map((n) => (
                <li key={n.href}>
                  <Link href={n.href}>{n.label}</Link>
                </li>
              ))}
              <li>
                <Link href="/prenota">Prenota</Link>
              </li>
            </ul>
          </div>
        </div>

        <div className="footer-legal">
          <p>
            <b style={{ color: "#dbe5f3" }}>{SITE.legalName}</b> · Direttore Sanitario {SITE.legal.medicalDirector}, {SITE.legal.medicalDirectorRegistry} · {SITE.legal.insurance} · P.IVA {SITE.legal.vat}
          </p>
          <p>
            Le informazioni presenti nel sito hanno carattere esclusivamente informativo e non sostituiscono la visita medica. Immagini e modelli 3D sono rappresentazioni illustrative.
          </p>
          <div className="footer-bottom">
            <span>
              © {new Date().getFullYear()} {SITE.legalName} ·{" "}
              <Link href="/privacy-policy">Privacy Policy</Link> · <Link href="/cookie-policy">Cookie Policy</Link> ·{" "}
              <Link href="/trasparenza">Trasparenza normativa</Link> · <CookieSettingsLink />
            </span>
            {settings.showCredit && (
              <a href={SITE.credit.url} target="_blank" rel="noopener">
                {SITE.credit.label}
              </a>
            )}
          </div>
        </div>
      </div>
    </footer>
  );
}
