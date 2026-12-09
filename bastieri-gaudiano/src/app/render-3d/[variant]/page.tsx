import type { Metadata } from "next";
import RenderClient from "./RenderClient";

export const metadata: Metadata = { robots: { index: false, follow: false } };

const VARIANTS = ["arch", "anatomy", "implant", "prosthesis", "crown", "veneer", "aligner", "endo", "caries", "perio", "gingivitis", "abscess", "wisdom", "hygiene", "whitening", "hero", "experience"];

export function generateStaticParams() {
  return VARIANTS.map((variant) => ({ variant }));
}

/** Pagina tecnica usata da scripts/render-3d-images.mjs per generare le immagini statiche alternative. */
export default async function Page({ params }: { params: Promise<{ variant: string }> }) {
  const { variant } = await params;
  return <RenderClient variant={variant} />;
}
