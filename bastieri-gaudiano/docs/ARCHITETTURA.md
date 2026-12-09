# Struttura del codice

```
bastieri-gaudiano/
├─ src/
│  ├─ app/
│  │  ├─ layout.tsx               layout radice: metadati, font, consenso cookie
│  │  ├─ (site)/                  sito pubblico (header, footer, barra mobile, assistente)
│  │  │  ├─ page.tsx              homepage
│  │  │  ├─ trattamenti/[slug]    pagine dei trattamenti
│  │  │  ├─ esplora-il-tuo-sorriso Dental 3D Experience
│  │  │  ├─ tour-virtuale, il-centro, team, tecnologie, blog, pubblicazioni,
│  │  │  │  recensioni, faq, contatti, prenota, appuntamento/[token],
│  │  │  │  privacy-policy, cookie-policy, trasparenza
│  │  ├─ admin/                   pannello amministrativo (client) + schemi dei contenuti
│  │  ├─ api/                     API: prenotazioni, contatti, recensioni, calendario, cron, admin/*
│  │  ├─ render-3d/[variant]      pagine tecniche per generare le immagini 3D (non indicizzate)
│  │  ├─ sitemap.ts, robots.ts, manifest.ts
│  │  └─ globals.css              design system (colori, tipografia, componenti, animazioni)
│  ├─ components/
│  │  ├─ dental/                  modelli e scene 3D (vedi MODELLI-3D.md)
│  │  ├─ Hero, Header, Footer, BottomBar, Assistant, BookingWizard, ContactForm,
│  │  │  TourViewer, Reviews, MapEmbed, consent, ui, Icons, Logo, Reveal
│  └─ lib/
│     ├─ site.ts                  dati dello studio e menu
│     ├─ treatments.ts, posts.ts, content.ts   contenuti predefiniti (bozze)
│     ├─ store.ts                 archivio dati: Supabase o file JSON
│     ├─ data.ts                  lettura dei contenuti per le pagine
│     ├─ auth.ts, security.ts, api.ts          autenticazione, ruoli, protezioni
│     ├─ booking-shared.ts        logica di prenotazione e disponibilità
│     ├─ notify.ts                email
│     ├─ seo.ts, redirects.ts     metadati, dati strutturati, redirect
├─ public/                        immagini 3D statiche, icone, og.jpg
├─ scripts/                       render-3d-images.mjs, hash-password.mjs
├─ supabase/schema.sql            struttura del database
├─ docs/                          documentazione
├─ .env.example                   variabili d'ambiente (senza valori reali)
└─ vercel.json                    pianificazione dei promemoria
```

## Dati

Un'unica tabella `documents (collection, id, data jsonb, updated_at)` contiene tutte le collezioni:

| Collezione | Contenuto |
|---|---|
| `settings` | impostazioni (un solo documento `settings`): orari, disponibilità, WhatsApp, social, video, avviso, credito |
| `treatments`, `technologies`, `team`, `posts`, `publications`, `faq`, `tour` | contenuti del sito |
| `media` | file caricati |
| `bookings` | richieste di appuntamento (dati personali) |
| `messages` | messaggi del modulo contatti (dati personali) |
| `users` | utenti del pannello (hash delle password) |
| `audit` | registro operazioni |

Se una collezione di contenuti è vuota si usano i valori predefiniti in `src/lib/*.ts`; al primo salvataggio vengono copiati nell'archivio.

## Rendering

- Le pagine pubbliche sono generate staticamente e rigenerate a ogni modifica dal pannello (`revalidatePath`). Risultato: tempi di caricamento minimi.
- Le scene 3D sono componenti client caricati solo quando entrano nello schermo e solo su dispositivi adatti; altrimenti si mostra l'immagine WebP.
- Le API sono route handler Next.js eseguite sul server.

## Tecnologie

Next.js 15 (App Router), React 19, TypeScript, Tailwind CSS 4, Motion (animazioni), Three.js con React Three Fiber e Drei (3D), zod (validazione), font Inter e Manrope ospitati localmente (nessuna richiesta a Google Fonts). Nessun servizio a pagamento obbligatorio.

## Aggiungere un trattamento

1. Pannello → Trattamenti → Nuovo: titolo, slug, testi, scena 3D, FAQ.
2. La pagina `/trattamenti/<slug>` e la voce nella sitemap si creano da sole.
3. Per una nuova scena 3D: aggiungere la variante in `ModelVariant` (`src/lib/treatments.ts`) e la scena in `TreatmentScene.tsx`, poi `npm run render:3d`.
