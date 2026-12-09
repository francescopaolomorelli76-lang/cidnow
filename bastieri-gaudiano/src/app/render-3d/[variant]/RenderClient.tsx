"use client";
import dynamic from "next/dynamic";
import type { ModelVariant } from "@/lib/treatments";

const TreatmentCanvas = dynamic(() => import("@/components/dental/TreatmentScene"), { ssr: false });
const HeroScene = dynamic(() => import("@/components/dental/HeroScene"), { ssr: false });
const DentalExperience = dynamic(() => import("@/components/dental/DentalExperience"), { ssr: false });

export default function RenderClient({ variant }: { variant: string }) {
  if (variant === "hero")
    return (
      <div style={{ position: "fixed", inset: 0, background: "linear-gradient(180deg,#06142b,#0a1d3c)" }}>
        <HeroScene reduced />
      </div>
    );
  if (variant === "experience")
    return (
      <div style={{ padding: 16 }}>
        <DentalExperience />
      </div>
    );
  return (
    <div id="render-box" style={{ width: 1200, height: 900, background: "radial-gradient(120% 90% at 50% 15%, #ffffff 0%, #eef3f6 55%, #dfe8ee 100%)" }}>
      <TreatmentCanvas variant={variant as ModelVariant} still labels={false} interactive={false} preserve />
    </div>
  );
}
