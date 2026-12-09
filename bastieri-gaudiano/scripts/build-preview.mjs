/**
 * Anteprima statica navigabile (cartella out/), senza server.
 * Le route API non possono essere esportate staticamente: durante la build vengono
 * spostate temporaneamente fuori da src/app e poi ripristinate (anche in caso di errore).
 * Uso: npm run build:preview
 */
import { spawnSync } from "node:child_process";
import { renameSync, existsSync, mkdirSync } from "node:fs";
import { join } from "node:path";

const root = new URL("..", import.meta.url).pathname;
const park = join(root, ".preview-parked");
const moved = ["src/app/api", "src/app/sitemap.ts", "src/app/robots.ts", "src/app/manifest.ts"];

mkdirSync(park, { recursive: true });
const done = [];
try {
  for (const rel of moved) {
    const from = join(root, rel);
    if (!existsSync(from)) continue;
    renameSync(from, join(park, rel.replaceAll("/", "__")));
    done.push(rel);
  }
  const r = spawnSync("npx", ["next", "build"], {
    cwd: root,
    stdio: "inherit",
    env: { ...process.env, PREVIEW_STATIC: "1", NEXT_PUBLIC_STATIC_PREVIEW: "1" },
  });
  if (r.status !== 0) process.exitCode = r.status ?? 1;
} finally {
  for (const rel of done) renameSync(join(park, rel.replaceAll("/", "__")), join(root, rel));
}
console.log(process.exitCode ? "Build dell'anteprima non riuscita." : "Anteprima statica pronta in out/");
