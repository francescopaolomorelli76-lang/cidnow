import type { MetadataRoute } from "next";
import { SITE } from "@/lib/site";

export default function manifest(): MetadataRoute.Manifest {
  return {
    name: SITE.name,
    short_name: SITE.shortName,
    start_url: "/",
    display: "standalone",
    background_color: "#f6f7f4",
    theme_color: "#0a1d3c",
    lang: "it",
    icons: [{ src: "/favicon.svg", sizes: "any", type: "image/svg+xml" }, { src: "/apple-touch-icon.png", sizes: "180x180", type: "image/png" }],
  };
}
