import type { NextConfig } from "next";
import { legacyRedirects } from "./src/lib/redirects";

/**
 * PREVIEW_STATIC=1 produce un'anteprima statica navigabile (cartella `out/`):
 * le API, il pannello amministrativo e i moduli non sono attivi in quella modalità.
 * In produzione il sito gira come applicazione Next.js completa (Node / Vercel).
 */
const isStatic = process.env.PREVIEW_STATIC === "1";

const csp = [
  "default-src 'self'",
  "script-src 'self' 'unsafe-inline'" + (process.env.NODE_ENV === "development" ? " 'unsafe-eval'" : ""),
  "style-src 'self' 'unsafe-inline'",
  "img-src 'self' data: blob: https://*.supabase.co https://lh3.googleusercontent.com https://maps.gstatic.com https://maps.googleapis.com",
  "media-src 'self' blob: https://*.supabase.co",
  "font-src 'self' data:",
  "connect-src 'self' https://*.supabase.co",
  "frame-src https://www.google.com https://maps.google.com https://www.youtube-nocookie.com",
  "worker-src 'self' blob:",
  "object-src 'none'",
  "base-uri 'self'",
  "form-action 'self'",
  "frame-ancestors 'none'",
  "upgrade-insecure-requests",
].join("; ");

const securityHeaders = [
  { key: "Content-Security-Policy", value: csp },
  { key: "Strict-Transport-Security", value: "max-age=63072000; includeSubDomains; preload" },
  { key: "X-Content-Type-Options", value: "nosniff" },
  { key: "X-Frame-Options", value: "DENY" },
  { key: "Referrer-Policy", value: "strict-origin-when-cross-origin" },
  { key: "Permissions-Policy", value: "camera=(), microphone=(), geolocation=(), payment=(), usb=()" },
  { key: "Cross-Origin-Opener-Policy", value: "same-origin" },
];

const config: NextConfig = {
  reactStrictMode: true,
  poweredByHeader: false,
  // In modalità anteprima statica le API (file route.ts) sono escluse dalla build.
  pageExtensions: isStatic ? ["tsx"] : ["tsx", "ts"],
  ...(isStatic
    ? { output: "export", trailingSlash: true, images: { unoptimized: true } }
    : {
        images: {
          formats: ["image/avif", "image/webp"],
          remotePatterns: [
            { protocol: "https", hostname: "*.supabase.co" },
            { protocol: "https", hostname: "lh3.googleusercontent.com" },
          ],
        },
        async headers() {
          return [
            { source: "/:path*", headers: securityHeaders },
            {
              source: "/images/:path*",
              headers: [{ key: "Cache-Control", value: "public, max-age=31536000, immutable" }],
            },
          ];
        },
        async redirects() {
          return legacyRedirects;
        },
      }),
};

export default config;
