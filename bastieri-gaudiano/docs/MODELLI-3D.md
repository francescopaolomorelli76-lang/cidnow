# Modelli 3D

## Come sono fatti

I modelli dentali sono **generati via codice** (geometria procedurale in Three.js), non scaricati da librerie esterne: nessun problema di licenze, peso minimo (nessun file GLB da scaricare) e piena possibilità di animare ogni parte.

Unità di misura: 1 unità = 1 mm. Le dimensioni di corone e radici seguono i valori medi anatomici per ogni dente (`UPPER` e `LOWER` in `src/components/dental/geometry.ts`).

| File | Contenuto |
|---|---|
| `geometry.ts` | dimensioni dei denti, corone (sezione a superellisse con cuspidi), radici e tronco radicolare, camera pulpare e canali, impianto, moncone, faccetta, arcata (curva e numerazione FDI), gengiva |
| `models.tsx` | materiali (smalto, dentina, polpa, titanio, osso), luci da studio, dente completo, impianto, blocchi di osso e gengiva, arcate complete |
| `ArchScene.tsx` | arcata interattiva della Dental 3D Experience: selezione, sezione, raggi X, patologie e animazioni dei trattamenti |
| `DentalExperience.tsx` | interfaccia della pagina «Esplora il tuo sorriso» |
| `TreatmentScene.tsx` | una scena per ogni trattamento o patologia (usata nelle pagine dei trattamenti e per le immagini statiche) |
| `HeroScene.tsx` | arcata animata della homepage (finché non c'è il video) |
| `capability.ts` | rilevamento di WebGL e delle prestazioni del dispositivo, movimento ridotto, caricamento quando visibile |

Numerazione FDI: quadrante 1 superiore destro del paziente, 2 superiore sinistro, 3 inferiore sinistro, 4 inferiore destro; cifra delle unità da 1 (incisivo centrale) a 8 (terzo molare).

## Immagini statiche (fallback)

In `public/images/3d/` ci sono le immagini WebP di ogni scena e della homepage, usate:
- nelle schede dei trattamenti e del blog;
- al posto del 3D su dispositivi senza WebGL, con poca memoria, con risparmio dati attivo o con movimento ridotto;
- come poster della homepage e come immagine Open Graph (`public/og.jpg`).

Dopo ogni modifica ai modelli vanno rigenerate:

```bash
npm run build && npm start      # oppure npm run dev
npm run render:3d               # RENDER_BASE=http://localhost:3100 se usi un'altra porta
```

Lo script apre le pagine tecniche `/render-3d/<variante>` con Chromium (Playwright) e salva le immagini.

## Sostituire con modelli GLB professionali

Se lo studio commissiona modelli GLB a un 3D artist (es. da scansioni o modelli scolpiti):

1. Ottimizza il file: `npx @gltf-transform/cli optimize input.glb output.glb --compress draco --texture-compress webp` (obiettivo: meno di 2–3 MB).
2. Mettilo in `public/models/` o caricalo dal pannello (Media).
3. In `TreatmentScene.tsx` sostituisci la scena procedurale con un componente che usa `useGLTF("/models/nome.glb")` di `@react-three/drei` (già installato), mantenendo la stessa cornice `TreatmentCanvas`.
4. Se il modello ha nodi separati (smalto, dentina, polpa…), le animazioni si ottengono agendo sui nodi per nome, come avviene oggi con le mesh `enamel`, `dentin`, `pulp`, `roots`.
5. Rigenera le immagini statiche.

Requisiti consigliati per i GLB: scala in millimetri, origine al colletto, asse Y verso l'occlusale, materiali PBR, nessuna texture oltre 2048 px.

## Accuratezza

Le rappresentazioni sono **schematiche e a scopo informativo**. Prima della pubblicazione un odontoiatra dello studio dovrebbe controllarle, in particolare le animazioni dei trattamenti (impianto, faccette, allineatori, devitalizzazione, corona) e le patologie.
