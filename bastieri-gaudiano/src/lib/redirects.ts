/**
 * Reindirizzamenti 301 dalle URL del vecchio sito alle nuove pagine.
 * IMPORTANTE: prima della pubblicazione esportare l'elenco completo delle URL
 * indicizzate (sitemap del sito attuale + Google Search Console) e completare
 * questa tabella. Le voci qui sotto sono quelle deducibili dai materiali ricevuti.
 */
export const legacyRedirects: { source: string; destination: string; permanent: boolean }[] = [
  { source: "/home", destination: "/", permanent: true },
  { source: "/lo-studio", destination: "/il-centro", permanent: true },
  { source: "/studio", destination: "/il-centro", permanent: true },
  { source: "/contatti-2", destination: "/contatti", permanent: true },
  { source: "/category/:cat", destination: "/blog?categoria=:cat", permanent: true },
  { source: "/privacy-policy-2", destination: "/privacy-policy", permanent: true },
];
