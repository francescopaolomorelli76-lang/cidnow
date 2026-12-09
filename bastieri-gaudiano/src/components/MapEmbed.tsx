"use client";
import { useConsent } from "./consent";
import { SITE, directionsLink, mapsEmbed, mapsLink } from "@/lib/site";
import { IconPin, IconExternal } from "./Icons";

/** Mappa Google caricata solo dopo il consenso ai contenuti di terze parti. */
export default function MapEmbed({ height = 380 }: { height?: number }) {
  const { consent, save } = useConsent();
  if (consent?.functional)
    return (
      <iframe
        title={`Mappa: ${SITE.name}`}
        src={mapsEmbed}
        loading="lazy"
        referrerPolicy="no-referrer-when-downgrade"
        style={{ width: "100%", height, border: 0, borderRadius: 24, boxShadow: "var(--shadow-2)" }}
      />
    );
  return (
    <div
      className="card"
      style={{
        height,
        display: "grid",
        placeItems: "center",
        textAlign: "center",
        padding: 24,
        background: "radial-gradient(400px 260px at 50% 40%, #e9fbf3, #eef3f6 60%, #e3eaef)",
      }}
    >
      <div style={{ display: "grid", gap: 14, justifyItems: "center", maxWidth: 360 }}>
        <span className="feature-icon" style={{ width: 56, height: 56, borderRadius: 18, display: "grid", placeItems: "center", background: "#fff", color: "var(--emerald-deep)", boxShadow: "var(--shadow-1)" }}>
          <IconPin className="w-7 h-7" />
        </span>
        <p style={{ fontWeight: 600, color: "var(--navy)" }}>
          {SITE.address.street}, {SITE.address.postalCode} {SITE.address.city}
        </p>
        <p style={{ fontSize: "0.85rem", color: "var(--muted)" }}>La mappa interattiva è fornita da Google e viene caricata solo con il tuo consenso.</p>
        <div style={{ display: "flex", flexWrap: "wrap", gap: 8, justifyContent: "center" }}>
          <button className="btn btn-navy btn-sm" onClick={() => save(true)}>
            Mostra la mappa
          </button>
          <a className="btn btn-ghost btn-sm" href={mapsLink} target="_blank" rel="noopener noreferrer">
            Apri in Google Maps <IconExternal />
          </a>
        </div>
        <a className="link-arrow" href={directionsLink} target="_blank" rel="noopener noreferrer">
          Calcola il percorso
        </a>
      </div>
    </div>
  );
}
