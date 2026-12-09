import type { MetadataRoute } from "next";
import { SITE, NAV } from "@/lib/site";
import { getPosts, getTreatments } from "@/lib/data";

export default async function sitemap(): Promise<MetadataRoute.Sitemap> {
  const [treatments, posts] = await Promise.all([getTreatments(), getPosts()]);
  const now = new Date();
  return [
    ...NAV.map((n) => ({ url: `${SITE.url}${n.href}`, lastModified: now, changeFrequency: "monthly" as const, priority: n.href === "/" ? 1 : 0.7 })),
    { url: `${SITE.url}/prenota`, lastModified: now, priority: 0.8 },
    ...treatments.map((t) => ({ url: `${SITE.url}/trattamenti/${t.slug}`, lastModified: now, priority: 0.8 })),
    ...posts.map((p) => ({ url: `${SITE.url}/blog/${p.slug}`, lastModified: new Date(p.updatedAt), priority: 0.6 })),
    ...["/privacy-policy", "/cookie-policy", "/trasparenza"].map((p) => ({ url: `${SITE.url}${p}`, lastModified: now, priority: 0.2 })),
  ];
}
