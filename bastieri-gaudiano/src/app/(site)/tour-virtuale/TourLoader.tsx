"use client";
import dynamic from "next/dynamic";
import type { TourRoom } from "@/lib/content";

const TourViewer = dynamic(() => import("@/components/TourViewer"), { ssr: false, loading: () => <div className="tour-stage" aria-busy="true" /> });

export default function TourLoader({ rooms }: { rooms: TourRoom[] }) {
  return <TourViewer rooms={rooms} />;
}
