import type { Metadata } from "next";
import { SITE } from "./site";

export function pageMeta({ title, description, path, image, type = "website" }: { title: string; description: string; path: string; image?: string; type?: "website" | "article" }): Metadata {
  const url = `${SITE.url}${path}`;
  const img = image || "/og.jpg";
  return {
    title,
    description,
    alternates: { canonical: url },
    openGraph: { title, description, url, siteName: SITE.name, locale: "it_IT", type, images: [{ url: img, width: 1200, height: 630, alt: title }] },
    twitter: { card: "summary_large_image", title, description, images: [img] },
  };
}

export function dentistJsonLd(hours?: { day: string; open: boolean; slots: string }[]) {
  const dayMap: Record<string, string> = { Lunedì: "Monday", Martedì: "Tuesday", Mercoledì: "Wednesday", Giovedì: "Thursday", Venerdì: "Friday", Sabato: "Saturday", Domenica: "Sunday" };
  const spec = (hours || [])
    .filter((h) => h.open && h.slots)
    .flatMap((h) =>
      h.slots.split(",").map((r) => {
        const [opens, closes] = r.trim().split("-");
        return { "@type": "OpeningHoursSpecification", dayOfWeek: dayMap[h.day], opens, closes };
      }),
    );
  return {
    "@context": "https://schema.org",
    "@type": "Dentist",
    "@id": `${SITE.url}/#dentist`,
    name: SITE.name,
    url: SITE.url,
    telephone: SITE.phoneE164,
    email: SITE.email,
    image: `${SITE.url}/og.jpg`,
    foundingDate: String(SITE.foundedYear),
    address: {
      "@type": "PostalAddress",
      streetAddress: SITE.address.street,
      postalCode: SITE.address.postalCode,
      addressLocality: SITE.address.city,
      addressRegion: SITE.address.province,
      addressCountry: SITE.address.country,
    },
    geo: { "@type": "GeoCoordinates", latitude: SITE.geo.lat, longitude: SITE.geo.lng },
    areaServed: ["Matera", "Provincia di Matera", "Basilicata"],
    vatID: SITE.legal.vat,
    ...(spec.length ? { openingHoursSpecification: spec } : {}),
  };
}

export function breadcrumbJsonLd(items: { name: string; path: string }[]) {
  return {
    "@context": "https://schema.org",
    "@type": "BreadcrumbList",
    itemListElement: items.map((it, i) => ({ "@type": "ListItem", position: i + 1, name: it.name, item: `${SITE.url}${it.path}` })),
  };
}

export function faqJsonLd(faqs: { q: string; a: string }[]) {
  return {
    "@context": "https://schema.org",
    "@type": "FAQPage",
    mainEntity: faqs.map((f) => ({ "@type": "Question", name: f.q, acceptedAnswer: { "@type": "Answer", text: f.a } })),
  };
}

export function JsonLd({ data }: { data: unknown }) {
  return { __html: JSON.stringify(data).replace(/</g, "\\u003c") };
}
