"use client";
import Link from "next/link";
import { usePathname } from "next/navigation";
import { useEffect, useState } from "react";
import { AnimatePresence, motion } from "motion/react";
import { NAV } from "@/lib/site";
import { Logo } from "./Logo";
import { IconCalendar } from "./Icons";

// tutte le pagine pubbliche iniziano con una hero scura sotto l'header trasparente
const DARK_HERO = (p: string) => !p.startsWith("/admin");

export default function Header() {
  const pathname = usePathname() || "/";
  const [scrolled, setScrolled] = useState(false);
  const [open, setOpen] = useState(false);
  const onDark = DARK_HERO(pathname);

  useEffect(() => {
    const onScroll = () => setScrolled(window.scrollY > 24);
    onScroll();
    window.addEventListener("scroll", onScroll, { passive: true });
    return () => window.removeEventListener("scroll", onScroll);
  }, []);

  useEffect(() => setOpen(false), [pathname]);
  useEffect(() => {
    document.documentElement.style.overflow = open ? "hidden" : "";
    const onKey = (e: KeyboardEvent) => e.key === "Escape" && setOpen(false);
    window.addEventListener("keydown", onKey);
    return () => window.removeEventListener("keydown", onKey);
  }, [open]);

  if (pathname.startsWith("/admin")) return null;
  const desktopNav = NAV.filter((n) => ["/il-centro", "/team", "/trattamenti", "/tecnologie", "/esplora-il-tuo-sorriso", "/blog", "/contatti"].includes(n.href));
  const cls = `site-header ${scrolled || open ? "is-scrolled" : "is-top"} ${onDark && !open ? "on-dark" : ""}`;

  return (
    <>
      <header className={cls}>
        <div className="container bar">
          <Link href="/" className="brand" aria-label="Bastieri & Gaudiano — Home">
            <Logo />
          </Link>
          <nav className="nav-desktop" aria-label="Navigazione principale">
            {desktopNav.map((n) => (
              <Link key={n.href} href={n.href} aria-current={pathname.startsWith(n.href) ? "page" : undefined}>
                {n.href === "/esplora-il-tuo-sorriso" ? "3D Experience" : n.label}
              </Link>
            ))}
          </nav>
          <div className="header-actions">
            <Link href="/prenota" className="btn btn-primary btn-sm header-cta-desktop">
              <IconCalendar /> Prenota una visita
            </Link>
            <button className="menu-btn" aria-expanded={open} aria-controls="mobile-menu" aria-label={open ? "Chiudi il menu" : "Apri il menu"} onClick={() => setOpen((o) => !o)}>
              <span />
              <span />
              <span />
            </button>
          </div>
        </div>
      </header>
      <AnimatePresence>
        {open && (
          <motion.div
            id="mobile-menu"
            className="mobile-menu"
            initial={{ opacity: 0, clipPath: "circle(0% at 92% 4%)" }}
            animate={{ opacity: 1, clipPath: "circle(150% at 92% 4%)" }}
            exit={{ opacity: 0, clipPath: "circle(0% at 92% 4%)" }}
            transition={{ duration: 0.55, ease: [0.22, 1, 0.36, 1] }}
          >
            <div className="container">
              <nav aria-label="Menu">
                {[...NAV, { href: "/prenota", label: "Prenota una visita" }].map((n, i) => (
                  <motion.div key={n.href} initial={{ opacity: 0, y: 16 }} animate={{ opacity: 1, y: 0 }} transition={{ delay: 0.08 + i * 0.03, duration: 0.45 }}>
                    <Link href={n.href} aria-current={(n.href === "/" ? pathname === "/" : pathname.startsWith(n.href)) ? "page" : undefined}>
                      {n.label}
                    </Link>
                  </motion.div>
                ))}
              </nav>
            </div>
          </motion.div>
        )}
      </AnimatePresence>
    </>
  );
}
