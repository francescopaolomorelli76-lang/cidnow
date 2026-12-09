"use client";
import dynamic from "next/dynamic";
import Link from "next/link";
import { useEffect, useRef, useState } from "react";
import { useCapability, useReducedMotion } from "./dental/capability";
import { IconCalendar, IconArrow, IconPin, IconShield, IconClock } from "./Icons";
import { SITE } from "@/lib/site";

const HeroScene = dynamic(() => import("./dental/HeroScene"), { ssr: false });

/**
 * Hero cinematografica.
 * - Con il filmato originale dello studio (impostato dal pannello): video a tutto schermo,
 *   autoplay senza audio, loop, versione mobile dedicata, poster.
 * - Senza filmato: scena 3D dell'arcata con luce smeraldo (fallback statico per dispositivi poco potenti).
 */
export default function Hero({ videoUrl, videoMobileUrl, posterUrl }: { videoUrl: string; videoMobileUrl: string; posterUrl: string }) {
  const media = useRef<HTMLDivElement>(null);
  const content = useRef<HTMLDivElement>(null);
  const cap = useCapability();
  const reduced = useReducedMotion();
  const [mobile, setMobile] = useState(false);

  useEffect(() => {
    setMobile(window.matchMedia("(max-width: 700px)").matches);
    if (reduced) return;
    let raf = 0;
    const onScroll = () => {
      cancelAnimationFrame(raf);
      raf = requestAnimationFrame(() => {
        const y = Math.min(window.scrollY, window.innerHeight);
        if (media.current) media.current.style.transform = `translate3d(0, ${y * 0.28}px, 0) scale(${1 + y / 4000})`;
        if (content.current) {
          content.current.style.transform = `translate3d(0, ${y * 0.12}px, 0)`;
          content.current.style.opacity = String(1 - y / (window.innerHeight * 0.9));
        }
      });
    };
    window.addEventListener("scroll", onScroll, { passive: true });
    return () => window.removeEventListener("scroll", onScroll);
  }, [reduced]);

  const src = mobile && videoMobileUrl ? videoMobileUrl : videoUrl;
  const poster = posterUrl || "/images/3d/hero.webp";

  return (
    <section className="hero" aria-label="Benvenuti">
      <div className="hero-bg-glow" />
      <div className="hero-media" ref={media}>
        {src ? (
          <video autoPlay={!reduced} muted loop playsInline preload="metadata" poster={poster} aria-hidden>
            <source src={src} type={src.endsWith(".webm") ? "video/webm" : "video/mp4"} />
          </video>
        ) : cap === "full" ? (
          <HeroScene reduced={reduced} />
        ) : cap !== "unknown" ? (
          // eslint-disable-next-line @next/next/no-img-element
          <img src={poster} alt="" aria-hidden />
        ) : null}
      </div>
      <div className="hero-shade" />
      <div className="container hero-layout">
        <div className="hero-content glass-hero" ref={content}>
          <p className="hero-kicker rise" style={{ ["--d" as string]: "150ms" }}>
            <span className="dot" /> {SITE.shortName} · Matera
          </p>
          <h1 className="rise" style={{ ["--d" as string]: "300ms" }}>
            Centro Polispecialistico <span className="soft">Dentale</span>
          </h1>
          <p className="lead rise" style={{ ["--d" as string]: "480ms" }}>
            {SITE.tagline}. Tecnologie digitali, un team multidisciplinare e percorsi di cura costruiti su di te.
          </p>
          <div className="hero-actions rise" style={{ ["--d" as string]: "640ms" }}>
            <Link href="/prenota" className="btn btn-primary btn-lg btn-pulse">
              <IconCalendar /> Prenota la tua visita
            </Link>
            <Link href="/il-centro" className="btn btn-glass btn-lg">
              Esplora il nostro centro <IconArrow />
            </Link>
          </div>
          <div className="hero-meta rise" style={{ ["--d" as string]: "800ms" }}>
            <span>
              <IconPin /> {SITE.address.street}, Matera
            </span>
            <span>
              <IconClock /> Dal {SITE.foundedYear}
            </span>
            <span>
              <IconShield /> Protocolli di sterilizzazione rigorosi
            </span>
          </div>
        </div>
        <ul className="hero-chips" aria-label="In evidenza">
          <li className="rise" style={{ ["--d" as string]: "900ms" }}>
            <b>Scanner</b>
            <span>intraorale digitale</span>
          </li>
          <li className="rise" style={{ ["--d" as string]: "1050ms" }}>
            <b>TAC 3D</b>
            <span>diagnosi tridimensionale</span>
          </li>
          <li className="rise" style={{ ["--d" as string]: "1200ms" }}>
            <b>Dal {SITE.foundedYear}</b>
            <span>a Matera</span>
          </li>
        </ul>
      </div>
      <a href="#scopri" className="scroll-cue" aria-label="Scorri verso il basso">
        <span className="mouse" aria-hidden />
        Scorri
      </a>
      <div className="hero-grid" aria-hidden />
    </section>
  );
}
