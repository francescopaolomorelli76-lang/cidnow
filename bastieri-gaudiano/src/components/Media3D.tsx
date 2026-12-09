"use client";
import dynamic from "next/dynamic";
import { useRef, useState } from "react";
import type { ModelVariant } from "@/lib/treatments";
import { useCapability, useInView, useReducedMotion } from "./dental/capability";
import { IconRotate } from "./Icons";

const TreatmentCanvas = dynamic(() => import("./dental/TreatmentScene"), { ssr: false });

/**
 * Modello 3D interattivo caricato solo quando visibile (lazy loading).
 * Su dispositivi poco potenti o senza WebGL mostra l'immagine pre-renderizzata.
 */
export default function Media3D({ variant, alt, height = 460, dark = false }: { variant: ModelVariant; alt: string; height?: number | string; dark?: boolean }) {
  const ref = useRef<HTMLDivElement>(null);
  const inView = useInView(ref, "300px");
  const cap = useCapability();
  const reduced = useReducedMotion();
  const [force, setForce] = useState(false);
  const live = inView && (cap === "full" || force);
  return (
    <div ref={ref} className={`canvas-box${dark ? " dark" : ""}`} style={{ height }} aria-label={alt} role="img">
      {live ? (
        <TreatmentCanvas variant={variant} still={reduced} dark={dark} />
      ) : (
        // eslint-disable-next-line @next/next/no-img-element
        <img src={`/images/3d/${variant}.webp`} alt={alt} loading="lazy" style={{ width: "100%", height: "100%", objectFit: "cover" }} />
      )}
      {live ? (
        <span className="canvas-hint">Trascina per ruotare · zoom con rotella o due dita</span>
      ) : (
        cap === "low" && (
          <button className="btn btn-ghost btn-sm" style={{ position: "absolute", left: 12, bottom: 12, background: "rgba(255,255,255,.14)", color: "#fff" }} onClick={() => setForce(true)}>
            <IconRotate /> Attiva il modello 3D
          </button>
        )
      )}
    </div>
  );
}
