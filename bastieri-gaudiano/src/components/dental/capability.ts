"use client";
import { useEffect, useState } from "react";

export type Capability = "unknown" | "full" | "low" | "none";

/** Rileva supporto WebGL e dispositivi poco potenti (per mostrare immagini alternative). */
export function detectCapability(): Capability {
  if (typeof window === "undefined") return "unknown";
  try {
    const c = document.createElement("canvas");
    const gl = (c.getContext("webgl2") || c.getContext("webgl")) as WebGLRenderingContext | null;
    if (!gl) return "none";
  } catch {
    return "none";
  }
  const nav = navigator as Navigator & { deviceMemory?: number; connection?: { saveData?: boolean } };
  if (nav.connection?.saveData) return "low";
  if ((nav.deviceMemory && nav.deviceMemory <= 2) || (navigator.hardwareConcurrency && navigator.hardwareConcurrency <= 2)) return "low";
  return "full";
}

export function useCapability() {
  const [cap, setCap] = useState<Capability>("unknown");
  useEffect(() => setCap(detectCapability()), []);
  return cap;
}

export function useReducedMotion() {
  const [r, setR] = useState(false);
  useEffect(() => {
    const mq = window.matchMedia("(prefers-reduced-motion: reduce)");
    setR(mq.matches);
    const on = () => setR(mq.matches);
    mq.addEventListener("change", on);
    return () => mq.removeEventListener("change", on);
  }, []);
  return r;
}

/** true quando l'elemento entra nel viewport (caricamento progressivo dei modelli 3D). */
export function useInView<T extends Element>(ref: React.RefObject<T | null>, rootMargin = "200px") {
  const [v, setV] = useState(false);
  useEffect(() => {
    const el = ref.current;
    if (!el || v) return;
    const io = new IntersectionObserver(([e]) => e.isIntersecting && setV(true), { rootMargin });
    io.observe(el);
    return () => io.disconnect();
  }, [ref, rootMargin, v]);
  return v;
}
