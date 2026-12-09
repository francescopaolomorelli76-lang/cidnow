"use client";
import Link from "next/link";
import { usePathname } from "next/navigation";
import { SITE, whatsappLink } from "@/lib/site";
import { IconCalendar, IconHome, IconPhone, IconTooth, IconWhatsApp } from "./Icons";

/** Barra inferiore discreta per smartphone: Home, Trattamenti, Prenota, Chiama, WhatsApp. */
export default function BottomBar({ whatsapp }: { whatsapp: string }) {
  const pathname = usePathname() || "/";
  if (pathname.startsWith("/admin")) return null;
  const wa = whatsappLink(whatsapp);
  return (
    <nav className="bottom-bar" aria-label="Accesso rapido">
      <Link href="/" aria-current={pathname === "/" ? "page" : undefined}>
        <IconHome />
        Home
      </Link>
      <Link href="/trattamenti" aria-current={pathname.startsWith("/trattamenti") ? "page" : undefined}>
        <IconTooth />
        Trattamenti
      </Link>
      <Link href="/prenota" className="is-primary" aria-current={pathname.startsWith("/prenota") ? "page" : undefined}>
        <IconCalendar />
        Prenota
      </Link>
      <a href={`tel:${SITE.phoneE164}`}>
        <IconPhone />
        Chiama
      </a>
      {wa ? (
        <a href={wa} target="_blank" rel="noopener noreferrer">
          <IconWhatsApp />
          WhatsApp
        </a>
      ) : (
        <Link href="/contatti">
          <IconWhatsApp />
          WhatsApp
        </Link>
      )}
    </nav>
  );
}
