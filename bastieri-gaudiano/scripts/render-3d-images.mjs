/**
 * Genera le immagini statiche alternative dei modelli 3D (WebP) usate:
 *  - nelle card dei trattamenti e del blog
 *  - come fallback per dispositivi senza WebGL o poco potenti
 *  - come poster della hero
 * Uso: avviare il sito (npm run dev) e poi `npm run render:3d` (richiede Playwright + Chromium).
 */
import { chromium } from "playwright";
import sharp from "sharp";
import { mkdir } from "node:fs/promises";

const BASE = process.env.RENDER_BASE || "http://localhost:3000";
const OUT = new URL("../public/images/3d/", import.meta.url).pathname;
const VARIANTS = ["arch", "anatomy", "implant", "prosthesis", "crown", "veneer", "aligner", "endo", "caries", "perio", "gingivitis", "abscess", "wisdom", "hygiene", "whitening"];

await mkdir(OUT, { recursive: true });
const browser = await chromium.launch({ args: ["--use-gl=angle", "--use-angle=swiftshader", "--enable-unsafe-swiftshader"] });
const page = await browser.newPage({ viewport: { width: 1200, height: 900 }, deviceScaleFactor: 1 });
for (const v of VARIANTS) {
  await page.goto(`${BASE}/render-3d/${v}`, { waitUntil: "networkidle" });
  await page.waitForTimeout(3500);
  const png = await page.locator("#render-box").screenshot();
  await sharp(png).resize(1200, 900).webp({ quality: 82 }).toFile(`${OUT}${v}.webp`);
  console.log("✓", v);
}
await page.setViewportSize({ width: 1920, height: 1080 });
await page.goto(`${BASE}/render-3d/hero`, { waitUntil: "networkidle" });
await page.waitForTimeout(4000);
const hero = await page.screenshot();
await sharp(hero).webp({ quality: 80 }).toFile(`${OUT}hero.webp`);
await sharp(hero).resize(1200, 630, { fit: "cover" }).jpeg({ quality: 82 }).toFile(new URL("../public/og.jpg", import.meta.url).pathname);
console.log("✓ hero + og");
await browser.close();
