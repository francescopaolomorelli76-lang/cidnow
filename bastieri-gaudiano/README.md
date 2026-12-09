# Bastieri & Gaudiano — nuovo sito web

Sito del **Centro Polispecialistico Dentale Bastieri & Gaudiano** (Matera).
Progettato e sviluppato da **FPM Web Design Tech**.

Il sito è scritto da zero, senza WordPress e senza template: Next.js (App Router), TypeScript,
Tailwind CSS, Motion, Three.js / React Three Fiber, con un pannello amministrativo integrato.

> **Stato: anteprima.** Testi sanitari, orari, team, fotografie, video e logo vanno verificati
> e forniti dallo studio prima della pubblicazione. Vedi [docs/VERIFICA-CONTENUTI.md](docs/VERIFICA-CONTENUTI.md).

## Funzionalità

| Area | Dove |
|---|---|
| Homepage cinematografica: video a tutto schermo (o arcata 3D finché il video non c'è), parallax, header che cambia allo scroll, indicatore di scroll | `src/components/Hero.tsx` |
| Dental 3D Experience: rotazione 360°, zoom anche touch, selezione del singolo dente con numerazione FDI, sezione interna, raggi X, patologie, animazioni di trattamento, ripristino della vista, immagini statiche per dispositivi poco potenti | `/esplora-il-tuo-sorriso`, `src/components/dental/` |
| 11 pagine trattamento SEO: immagine 3D, descrizione, indicazioni, fasi, FAQ, prenotazione | `/trattamenti/[slug]` |
| Tour virtuale 360° con hotspot, stanze collegate e video | `/tour-virtuale` |
| Prenotazione online: trattamento → giorno/ora (slot reali se configurati, altrimenti preferenza) → dati minimi → richiesta. **Mai confermata in automatico**: conferma la segreteria. Link personale per spostare o annullare, promemoria email, feed calendario | `/prenota`, `/appuntamento/[token]`, `src/app/api/booking` |
| Assistente digitale (trattamenti, FAQ, orari, contatti, prenotazione, WhatsApp; niente diagnosi o farmaci) | `src/components/Assistant.tsx` |
| Blog con categorie, ricerca, indice, articoli correlati, condivisione, autore, data di aggiornamento, fonti | `/blog` |
| Recensioni Google solo tramite API ufficiale autorizzata (altrimenti un semplice link) | `/recensioni` |
| Contatti, mappa (caricata solo con consenso), indicazioni stradali, modulo protetto | `/contatti` |
| Pannello amministrativo: richieste, calendario, disponibilità, orari, messaggi, comunicazioni, trattamenti, tecnologie, team, articoli, pubblicazioni, FAQ, tour, media, video della homepage, impostazioni, utenti e ruoli, registro operazioni, backup e ripristino | `/admin` |
| Mobile-first: barra inferiore (Home, Trattamenti, Prenota, Chiama, WhatsApp), menu animato | `BottomBar.tsx`, `Header.tsx` |
| SEO: metadati, Open Graph, sitemap, robots, dati strutturati (Dentist, MedicalProcedure, FAQPage, BreadcrumbList), redirect 301 dal vecchio sito | `src/lib/seo.ts`, `src/lib/redirects.ts` |
| Sicurezza e privacy: CSP e header di sicurezza, cookie di sessione firmati, ruoli, protezione CSRF, limitazione dei tentativi, anti-spam, consenso cookie, nessuna chiave nel codice client | `docs/SICUREZZA.md` |

## Avvio rapido (sviluppo)

```bash
cd bastieri-gaudiano
npm install
cp .env.example .env.local     # compila almeno SESSION_SECRET, ADMIN_EMAIL, ADMIN_PASSWORD
npm run dev                    # http://localhost:3000  — pannello: http://localhost:3000/admin
```

Requisiti: Node.js 20 o successivo.

Comandi utili:

| Comando | Cosa fa |
|---|---|
| `npm run dev` | Server di sviluppo |
| `npm run build` / `npm start` | Build e avvio in produzione |
| `npm run typecheck` | Controllo dei tipi TypeScript |
| `npm run render:3d` | Rigenera le immagini statiche dei modelli 3D (a server avviato) |
| `npm run admin:hash -- "password"` | Calcola l'hash di una password (recupero di emergenza) |

## Documentazione

- [Installazione e pubblicazione](docs/INSTALLAZIONE.md)
- [Manutenzione e gestione quotidiana](docs/MANUTENZIONE.md)
- [Verifica contenuti e conformità (prima di pubblicare)](docs/VERIFICA-CONTENUTI.md)
- [Migrazione SEO e redirect](docs/SEO-MIGRAZIONE.md)
- [Modelli 3D](docs/MODELLI-3D.md)
- [Integrazioni (calendario, email, recensioni, WhatsApp)](docs/INTEGRAZIONI.md)
- [Sicurezza e privacy](docs/SICUREZZA.md)
- [Struttura del codice](docs/ARCHITETTURA.md)

## Servizi esterni

Nessun servizio a pagamento è stato attivato. Tutti i servizi esterni sono **facoltativi** e si attivano solo
impostando le relative variabili d'ambiente: Supabase (database), Resend (email), Google Places API
(recensioni). Senza di essi il sito funziona comunque: dati su file, notifiche solo nei log, recensioni come link.
