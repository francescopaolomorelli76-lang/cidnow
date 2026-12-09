# Installazione e pubblicazione

Questa guida porta il sito dall'archivio sorgente a un indirizzo pubblico. Nessun passaggio richiede servizi a pagamento: i piani gratuiti indicati sono sufficienti per partire. **Ogni attivazione di un servizio va prima autorizzata dal titolare del progetto.**

## 1. Requisiti

- Node.js 20 LTS o successivo (`node -v`)
- Un account su un hosting compatibile con Next.js (consigliato: Vercel; in alternativa un VPS con Node.js)
- Per la produzione su Vercel o su hosting senza disco persistente: un progetto Supabase (piano gratuito)

## 2. Installazione locale

```bash
cd bastieri-gaudiano
npm install
cp .env.example .env.local
```

Compila in `.env.local` almeno:

| Variabile | Valore |
|---|---|
| `SESSION_SECRET` | stringa casuale di almeno 32 caratteri: `openssl rand -base64 48` |
| `ADMIN_EMAIL` | email del primo amministratore |
| `ADMIN_PASSWORD` | password di almeno 12 caratteri (cambiala dal pannello dopo il primo accesso) |

```bash
npm run dev            # http://localhost:3000
```

Il pannello si trova su `/admin`. Al primo accesso, se non esistono utenti, viene creato l'amministratore indicato in `ADMIN_EMAIL` / `ADMIN_PASSWORD`. Dopo il primo accesso conviene cambiare la password dal pannello (Utenti e ruoli) e togliere `ADMIN_PASSWORD` dalle variabili d'ambiente.

Senza Supabase i dati vengono salvati in file JSON nella cartella `data/` (esclusa da Git). Va bene in sviluppo e su un server con disco persistente.

## 3. Database (Supabase)

1. Crea un progetto su supabase.com (regione UE, ad esempio Francoforte).
2. Apri **SQL Editor** ed esegui il contenuto di `supabase/schema.sql`: crea la tabella `documents` con Row Level Security attiva e senza policy pubbliche, più il bucket `media` per foto, video e modelli 3D.
3. In **Project Settings → API** copia:
   - l'URL del progetto in `SUPABASE_URL`
   - la chiave `service_role` in `SUPABASE_SERVICE_ROLE_KEY`

> La chiave `service_role` resta **solo sul server**. Non va mai messa in una variabile `NEXT_PUBLIC_*` né nel codice: il browser non comunica mai direttamente con Supabase.

Al primo salvataggio dal pannello, i contenuti predefiniti (trattamenti, FAQ, tour…) vengono copiati nel database.

## 4. Pubblicazione su Vercel

1. Importa il repository su vercel.com e indica `bastieri-gaudiano` come **Root Directory**.
2. Framework: Next.js (rilevato automaticamente). Build command `npm run build`.
3. In **Settings → Environment Variables** inserisci le variabili di `.env.example` che ti servono, con i valori reali: `NEXT_PUBLIC_SITE_URL`, `SESSION_SECRET`, `ADMIN_EMAIL`, `ADMIN_PASSWORD`, `SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY`, `SUPABASE_BUCKET`, più quelle facoltative.
4. Deploy. Verifica il sito sull'indirizzo provvisorio `*.vercel.app` (che non viene indicizzato fino al collegamento del dominio, se `NEXT_PUBLIC_SITE_URL` punta al dominio definitivo).
5. `vercel.json` programma ogni giorno alle 16:00 UTC la chiamata a `/api/cron/reminders`, che invia i promemoria degli appuntamenti del giorno dopo. Vercel invia in automatico l'header `Authorization: Bearer CRON_SECRET` se la variabile `CRON_SECRET` è impostata.

> Su Vercel il disco non è persistente: **senza Supabase le modifiche dal pannello e le richieste di appuntamento andrebbero perse**. In produzione su Vercel Supabase è obbligatorio.

## 5. Pubblicazione su VPS (alternativa)

```bash
npm ci
npm run build
DATA_DIR=/var/lib/bastieri-gaudiano npm start   # porta 3000
```

- Usa un process manager (systemd o pm2) e un reverse proxy (Nginx o Caddy) con HTTPS (Let's Encrypt).
- Esegui un backup periodico della cartella `DATA_DIR` e di `public/uploads/`.
- Programma i promemoria con cron:
  `0 17 * * * curl -s -H "Authorization: Bearer $CRON_SECRET" https://www.example.it/api/cron/reminders`

## 6. Collegamento del dominio

**Da fare solo con l'autorizzazione dello studio e dopo la verifica dei contenuti.** Il sito attualmente online non va toccato prima di quel momento.

1. Completa la tabella dei redirect (`src/lib/redirects.ts`) seguendo `docs/SEO-MIGRAZIONE.md`.
2. Imposta `NEXT_PUBLIC_SITE_URL` sul dominio definitivo.
3. Aggiorna i record DNS secondo le istruzioni dell'hosting.
4. Verifica HTTPS, sitemap (`/sitemap.xml`), `robots.txt` e i redirect principali.
5. Invia la sitemap a Google Search Console.

## 7. Anteprima statica navigabile

Per mostrare il sito senza server (ad esempio da una cartella o da un hosting statico):

```bash
PREVIEW_STATIC=1 NEXT_PUBLIC_STATIC_PREVIEW=1 npx next build
# risultato nella cartella out/
```

Nell'anteprima statica le API sono escluse: i moduli mostrano un avviso invece di inviare dati e il pannello non è attivo. **Non usare questa modalità in produzione.**

## 8. Variabili d'ambiente

Tutte le variabili sono descritte in `.env.example`. Riepilogo:

| Variabile | Obbligatoria | Uso |
|---|---|---|
| `NEXT_PUBLIC_SITE_URL` | sì | URL canonico, sitemap, Open Graph, link nelle email |
| `SESSION_SECRET` | sì | firma dei cookie di sessione |
| `ADMIN_EMAIL`, `ADMIN_PASSWORD` | al primo avvio | creazione del primo amministratore |
| `SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY`, `SUPABASE_BUCKET` | in produzione su Vercel | database e archivio media |
| `DATA_DIR` | no | cartella dati su file (senza Supabase) |
| `RESEND_API_KEY`, `EMAIL_FROM`, `STAFF_NOTIFICATION_EMAIL` | no | email a pazienti e segreteria |
| `CALENDAR_FEED_TOKEN` | no | feed iCalendar degli appuntamenti confermati |
| `CRON_SECRET` | no | protezione dell'endpoint dei promemoria |
| `GOOGLE_PLACES_API_KEY`, `GOOGLE_PLACE_ID` | no | recensioni Google tramite API ufficiale |
