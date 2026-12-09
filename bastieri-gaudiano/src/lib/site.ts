/**
 * Dati di riferimento dello studio.
 * Fonte: materiali ricevuti (video e fotogrammi del sito attuale).
 * ⚠️ Tutti i dati vanno verificati con lo studio prima della pubblicazione.
 * Le impostazioni modificabili dal pannello (orari, WhatsApp, video…) sono in `settings`
 * nello store e sovrascrivono questi valori predefiniti.
 */
export const SITE = {
  name: "Centro Polispecialistico Dentale Bastieri & Gaudiano",
  shortName: "Bastieri & Gaudiano",
  legalName: "Studio Odontoiatrico Bastieri & Gaudiano",
  tagline: "La tua salute orale, la nostra priorità",
  url: process.env.NEXT_PUBLIC_SITE_URL || "https://www.bastieriegaudiano.it",
  foundedYear: 2008,
  address: {
    street: "Via Ugo La Malfa, 108",
    postalCode: "75100",
    city: "Matera",
    province: "MT",
    region: "Basilicata",
    country: "IT",
  },
  // Coordinate approssimative di Via Ugo La Malfa, Matera — da verificare
  geo: { lat: 40.6589, lng: 16.5918 },
  phone: "0835 334597",
  phoneE164: "+390835334597",
  email: "bastieri.gaudiano@gmail.com",
  mapsQuery: "Centro Odontoiatrico Bastieri & Gaudiano, Via Ugo La Malfa 108, 75100 Matera",
  legal: {
    medicalDirector: "Dott. Andrea Bastieri",
    medicalDirectorRegistry: "Iscritto all'Albo di Matera n° 222",
    insurance: "N° polizza 2022/03/2501749 Reale Mutua",
    vat: "01380700771",
  },
  // Collegamenti social (dal sito attuale); modificabili dal pannello (Impostazioni)
  social: {
    facebook: "https://www.facebook.com/bastieriegaudiano.it/",
    instagram: "https://www.instagram.com/studio.bastieri.e.gaudiano/",
    tiktok: "https://www.tiktok.com/@studio_bastieri_gaudiano",
  },
  credit: {
    label: "Designed & Developed by FPM Web Design Tech",
    url: "https://www.fpmwebdesigntech.it",
  },
} as const;

export const mapsLink = `https://www.google.com/maps/search/?api=1&query=${encodeURIComponent(SITE.mapsQuery)}`;
export const directionsLink = `https://www.google.com/maps/dir/?api=1&destination=${encodeURIComponent(SITE.mapsQuery)}`;
export const mapsEmbed = `https://www.google.com/maps?q=${encodeURIComponent(SITE.mapsQuery)}&output=embed`;

export function whatsappLink(number: string, text = "Buongiorno, vorrei informazioni sul Centro Bastieri & Gaudiano.") {
  const n = number.replace(/[^\d]/g, "");
  if (!n) return "";
  return `https://wa.me/${n}?text=${encodeURIComponent(text)}`;
}

export const NAV: { href: string; label: string }[] = [
  { href: "/", label: "Home" },
  { href: "/il-centro", label: "Il centro" },
  { href: "/team", label: "Il nostro team" },
  { href: "/trattamenti", label: "Trattamenti" },
  { href: "/tecnologie", label: "Tecnologie" },
  { href: "/esplora-il-tuo-sorriso", label: "Dental 3D Experience" },
  { href: "/tour-virtuale", label: "Tour virtuale" },
  { href: "/blog", label: "Blog" },
  { href: "/pubblicazioni", label: "Pubblicazioni" },
  { href: "/recensioni", label: "Recensioni" },
  { href: "/faq", label: "FAQ" },
  { href: "/contatti", label: "Contatti" },
];
