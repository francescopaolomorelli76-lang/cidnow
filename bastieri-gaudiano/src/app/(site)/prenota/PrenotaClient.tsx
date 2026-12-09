"use client";
import { useEffect, useState } from "react";
import BookingWizard from "@/components/BookingWizard";
import type { Availability } from "@/lib/content";

/** Legge ?trattamento=… lato client (compatibile con l'anteprima statica). */
export default function PrenotaClient({ treatments, availability }: { treatments: { slug: string; title: string; short: string }[]; availability: Availability }) {
  const [initial, setInitial] = useState<string | undefined>(undefined);
  const [ready, setReady] = useState(false);
  useEffect(() => {
    setInitial(new URLSearchParams(window.location.search).get("trattamento") ?? undefined);
    setReady(true);
  }, []);
  if (!ready) return <div style={{ minHeight: 420 }} aria-busy="true" />;
  return <BookingWizard treatments={treatments} availability={availability} initialTreatment={initial} />;
}
