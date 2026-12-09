"use client";
import dynamic from "next/dynamic";

const DentalExperience = dynamic(() => import("@/components/dental/DentalExperience"), {
  ssr: false,
  loading: () => (
    <div className="dx-stage" style={{ display: "grid", placeItems: "center", color: "var(--muted)" }} aria-busy="true">
      Caricamento dell&apos;esperienza 3D…
    </div>
  ),
});

export default function ExperienceLoader() {
  return <DentalExperience />;
}
