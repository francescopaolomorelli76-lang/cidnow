"use client";
import { useEffect, useRef, useState } from "react";
import { IconExternal, IconStar } from "./Icons";
import { mapsLink } from "@/lib/site";
import { STATIC_PREVIEW } from "./forms";

type Review = { rating: number; text: string; when: string; author: string; authorUrl: string };
type Data = { configured: boolean; rating?: number | null; total?: number | null; url?: string | null; reviews: Review[]; error?: boolean };

/**
 * Recensioni Google autentiche (API ufficiale Places, lato server).
 * Nessuna recensione viene inventata: se l'integrazione non è attiva
 * mostriamo soltanto il collegamento alla scheda Google dello studio.
 */
export default function Reviews({ googleUrl }: { googleUrl?: string }) {
  const [data, setData] = useState<Data | null>(null);
  const track = useRef<HTMLDivElement>(null);
  useEffect(() => {
    if (STATIC_PREVIEW) return setData({ configured: false, reviews: [] });
    fetch("/api/reviews")
      .then((r) => (r.ok ? r.json() : { configured: false, reviews: [] }))
      .then(setData)
      .catch(() => setData({ configured: false, reviews: [] }));
  }, []);
  const link = data?.url || googleUrl || mapsLink;
  const scroll = (dir: number) => {
    const el = track.current;
    if (el) el.scrollBy({ left: dir * el.clientWidth * 0.9, behavior: "smooth" });
  };

  if (!data) return <div className="card" style={{ height: 220 }} aria-busy="true" />;

  if (!data.configured || data.reviews.length === 0)
    return (
      <div className="card" style={{ padding: 28, display: "grid", gap: 14, justifyItems: "start" }}>
        <h3>Leggi le opinioni dei nostri pazienti</h3>
        <p style={{ color: "var(--muted)", maxWidth: "60ch" }}>
          Le recensioni sono pubblicate dai pazienti su Google. Puoi leggerle tutte, e lasciare la tua, direttamente sulla scheda ufficiale dello studio.
        </p>
        <div style={{ display: "flex", flexWrap: "wrap", gap: 10 }}>
          <a className="btn btn-navy" href={link} target="_blank" rel="noopener noreferrer">
            Recensioni su Google <IconExternal />
          </a>
        </div>
      </div>
    );

  return (
    <div style={{ display: "grid", gap: 18 }}>
      <div style={{ display: "flex", flexWrap: "wrap", alignItems: "center", justifyContent: "space-between", gap: 12 }}>
        <p style={{ display: "flex", alignItems: "center", gap: 10, fontWeight: 600, color: "var(--navy)" }}>
          {data.rating != null && (
            <>
              <span style={{ fontSize: "1.6rem", fontFamily: "var(--font-display)" }}>{data.rating.toFixed(1)}</span>
              <span className="stars" aria-label={`${data.rating} su 5`}>
                ★★★★★
              </span>
            </>
          )}
          {data.total != null && <span style={{ color: "var(--muted)", fontWeight: 500 }}>su {data.total} recensioni Google</span>}
        </p>
        <div style={{ display: "flex", gap: 8 }}>
          <button className="btn btn-ghost btn-sm" onClick={() => scroll(-1)} aria-label="Recensioni precedenti">
            ‹
          </button>
          <button className="btn btn-ghost btn-sm" onClick={() => scroll(1)} aria-label="Recensioni successive">
            ›
          </button>
        </div>
      </div>
      <div className="carousel" ref={track} tabIndex={0} aria-label="Recensioni Google" onKeyDown={(e) => (e.key === "ArrowRight" ? scroll(1) : e.key === "ArrowLeft" ? scroll(-1) : null)}>
        {data.reviews.map((r, i) => (
          <article key={i} className="card review">
            <span className="stars" aria-label={`${r.rating} stelle su 5`}>
              {Array.from({ length: 5 }, (_, k) => (
                <IconStar key={k} className={`inline w-4 h-4 ${k < r.rating ? "" : "opacity-25"}`} />
              ))}
            </span>
            <p style={{ color: "var(--ink)" }}>{r.text}</p>
            <p style={{ fontSize: "0.85rem", color: "var(--muted)" }}>
              <b style={{ color: "var(--navy)" }}>{r.author}</b> · {r.when}
            </p>
          </article>
        ))}
      </div>
      <p style={{ fontSize: "0.8rem", color: "var(--muted)" }}>
        Recensioni fornite da Google. <a href={link} target="_blank" rel="noopener noreferrer">Vedi tutte su Google</a>
      </p>
    </div>
  );
}
