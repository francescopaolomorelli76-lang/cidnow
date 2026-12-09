import type { Metadata, Viewport } from "next";
import "./globals.css";
import { SITE } from "@/lib/site";
import { ConsentProvider } from "@/components/consent";

export const metadata: Metadata = {
  metadataBase: new URL(SITE.url),
  title: { default: `${SITE.name} | Dentista a Matera`, template: `%s | ${SITE.shortName} Matera` },
  description:
    "Centro Polispecialistico Dentale a Matera dal 2008: implantologia, ortodonzia invisibile, igiene, estetica dentale e tecnologie digitali. Prenota una visita.",
  applicationName: SITE.shortName,
  // l'anteprima non deve mai finire nei motori di ricerca
  ...(process.env.NEXT_PUBLIC_STATIC_PREVIEW === "1" ? { robots: { index: false, follow: false } } : {}),
  formatDetection: { telephone: false },
  icons: { icon: "/favicon.svg", apple: "/apple-touch-icon.png" },
};

export const viewport: Viewport = {
  themeColor: "#0a1d3c",
  width: "device-width",
  initialScale: 1,
  viewportFit: "cover",
};

export default function RootLayout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="it">
      <body>
        <a href="#contenuto" className="skip-link">
          Vai al contenuto
        </a>
        <ConsentProvider>{children}</ConsentProvider>
      </body>
    </html>
  );
}
