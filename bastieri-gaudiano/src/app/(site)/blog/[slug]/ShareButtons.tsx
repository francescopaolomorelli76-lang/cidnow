"use client";
import { useEffect, useState } from "react";
import { IconFacebook, IconWhatsApp, IconMail } from "@/components/Icons";

/** Condivisione senza script di terze parti (semplici collegamenti). */
export default function ShareButtons({ url, title }: { url: string; title: string }) {
  const [copied, setCopied] = useState(false);
  const u = encodeURIComponent(url);
  const t = encodeURIComponent(title);
  const [canShare, setCanShare] = useState(false);
  useEffect(() => setCanShare("share" in navigator), []);
  return (
    <div className="toc" aria-label="Condividi">
      <b style={{ color: "var(--navy)" }}>Condividi</b>
      <div style={{ display: "flex", flexWrap: "wrap", gap: 8 }}>
        <a className="chip" style={{ display: "inline-flex", alignItems: "center", gap: 6 }} href={`https://wa.me/?text=${t}%20${u}`} target="_blank" rel="noopener noreferrer">
          <IconWhatsApp className="w-4 h-4" /> WhatsApp
        </a>
        <a className="chip" style={{ display: "inline-flex", alignItems: "center", gap: 6 }} href={`https://www.facebook.com/sharer/sharer.php?u=${u}`} target="_blank" rel="noopener noreferrer">
          <IconFacebook className="w-4 h-4" /> Facebook
        </a>
        <a className="chip" style={{ display: "inline-flex", alignItems: "center", gap: 6 }} href={`mailto:?subject=${t}&body=${u}`}>
          <IconMail className="w-4 h-4" /> Email
        </a>
        <button
          className="chip"
          onClick={async () => {
            try {
              if (canShare) await navigator.share({ title, url });
              else {
                await navigator.clipboard.writeText(url);
                setCopied(true);
              }
            } catch {}
          }}
        >
          {copied ? "Link copiato" : canShare ? "Altro…" : "Copia link"}
        </button>
      </div>
    </div>
  );
}
