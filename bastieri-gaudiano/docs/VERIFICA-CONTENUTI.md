# Verifica contenuti e conformità (prima della pubblicazione)

Il sito è pronto dal punto di vista tecnico, ma **non va pubblicato finché lo studio non ha verificato e approvato i punti seguenti**. I contenuti marcati come provvisori sono segnalati anche nel sito (avviso «Contenuto in revisione»).

## A. Materiali da ricevere dallo studio

- [ ] **Logo originale** in formato vettoriale (SVG o PDF) e **autorizzazione** all'uso. Finché manca, il sito usa un monogramma provvisorio. Per attivarlo: copiare il file in `public/brand/logo.svg` e impostare `USE_ORIGINAL_LOGO = true` in `src/components/Logo.tsx`.
- [ ] **Video originale** dello studio per la homepage (ambienti, professionisti, tecnologie), con liberatorie. Si carica dal pannello (Media → Video della homepage). Finché manca, la homepage mostra l'arcata 3D animata.
- [ ] **Fotografie autentiche**: ambienti, team, tecnologie. I riquadri «Fotografia in arrivo» vanno sostituiti tutti.
- [ ] **Panoramiche 360°** per il tour virtuale (reception, sala d'attesa, studi, sale operative, diagnostica). Fino ad allora il tour usa ambienti illustrativi chiaramente indicati come tali.
- [ ] **Orari di apertura** reali.
- [ ] **Numero WhatsApp** dedicato (se esiste). Senza numero, il pulsante WhatsApp rimanda al telefono.
- [ ] **Link ai profili social** ufficiali.
- [ ] **Team**: nomi, ruoli, specializzazioni, iscrizioni all'Albo, foto e consenso alla pubblicazione per ogni professionista. Al momento è presente solo il Direttore Sanitario, dai dati del sito attuale; gli altri profili sono segnaposto non visibili come persone reali.
- [ ] **Pubblicazioni** scientifiche (elenco con riferimenti).
- [ ] Elenco delle **tecnologie** effettivamente presenti in studio (scanner intraorale, TAC 3D, ecc.).
- [ ] **Agende reali** o fasce orarie prenotabili, se si vuole mostrare la disponibilità effettiva.

## B. Dati dello studio da confermare

- [ ] Denominazione: Centro Polispecialistico Dentale Bastieri & Gaudiano / Studio Odontoiatrico Bastieri & Gaudiano
- [ ] Indirizzo: Via Ugo La Malfa, 108 — 75100 Matera (e coordinate per la mappa)
- [ ] Telefono 0835 334597 — Email bastieri.gaudiano@gmail.com
- [ ] Direttore Sanitario: Dott. Andrea Bastieri, iscritto all'Albo di Matera n° 222
- [ ] Polizza: n° 2022/03/2501749 Reale Mutua
- [ ] Partita IVA 01380700771
- [ ] Anno di apertura (indicato 2008)
- [ ] PEC, eventuale autorizzazione sanitaria, codice univoco (se da riportare)

I dati si modificano in `src/lib/site.ts`.

## C. Contenuti sanitari

Ogni testo sanitario è stato scritto in modo prudente e generale, **ma deve essere letto e approvato da un professionista dello studio**:

- [ ] 11 pagine trattamento (descrizione, indicazioni, fasi, FAQ)
- [ ] 7 articoli del blog (in bozza: compaiono solo dopo la pubblicazione dal pannello), con le relative fonti
- [ ] FAQ generali
- [ ] Testi delle patologie e delle animazioni nella Dental 3D Experience
- [ ] Risposte dell'assistente digitale (`src/components/Assistant.tsx`)

Dopo la verifica, spuntare «Contenuto verificato» su ogni trattamento e articolo nel pannello.

## D. Comunicazione sanitaria (normativa italiana)

Riferimenti da verificare con il consulente dello studio: Legge 145/2018 art. 1 c. 525 (pubblicità sanitaria solo informativa), Codice di Deontologia Medica (artt. 55–57), linee guida FNOMCeO e indicazioni dell'Ordine provinciale.

- [ ] Nessuna promessa di risultato, nessun linguaggio promozionale o suggestivo
- [ ] Nessun prezzo civetta, sconto o offerta
- [ ] Nessuna immagine «prima/dopo» di pazienti senza consenso e verifica deontologica (al momento non ce ne sono)
- [ ] Titoli e specializzazioni dei professionisti esattamente come risultano dall'Albo
- [ ] Le immagini 3D sono dichiarate come rappresentazioni schematiche a scopo informativo (già presente)
- [ ] Recensioni: solo autentiche, solo tramite strumenti ufficiali Google; nessuna valutazione inventata (già così: senza API configurata è mostrato solo un link)

## E. Privacy e cookie (GDPR, Codice Privacy, Linee guida Garante sui cookie 2021)

- [ ] **Privacy policy** (`/privacy-policy`): la bozza va completata e approvata dal titolare/DPO: titolare, finalità, basi giuridiche, tempi di conservazione delle richieste di appuntamento, destinatari (hosting, Supabase, servizio email), trasferimenti extra UE, diritti.
- [ ] **Cookie policy** (`/cookie-policy`): il sito usa solo un cookie tecnico di sessione per il pannello e la memoria del consenso in localStorage; la mappa Google si carica solo dopo il consenso. Aggiornare se si aggiungono strumenti di analisi.
- [ ] Nomina dei responsabili del trattamento (hosting, Supabase, Resend, Google) e registro dei trattamenti
- [ ] Regione dei server UE per Supabase
- [ ] Tempo di conservazione delle richieste di appuntamento e dei messaggi (da definire, es. 24 mesi) e cancellazione periodica dal pannello
- [ ] Il modulo di prenotazione raccoglie solo dati minimi; **nessun campo per documenti clinici**. Le note libere avvisano di non inserire dati sanitari.
- [ ] Pagina **Trasparenza** (`/trasparenza`): completare con le informazioni obbligatorie

## F. Prima della messa online

- [ ] Redirect completi (`docs/SEO-MIGRAZIONE.md`)
- [ ] Variabili d'ambiente di produzione e `SESSION_SECRET` nuovo
- [ ] Password dell'amministratore cambiata, `ADMIN_PASSWORD` rimossa
- [ ] Prova completa: prenotazione, conferma, email, spostamento, annullamento, modulo contatti
- [ ] Prova su iPhone, Android, iPad e desktop
- [ ] Approvazione del credito nel footer «Designed & Developed by FPM Web Design Tech» (si attiva o disattiva in Impostazioni)
- [ ] Approvazione finale scritta dello studio

## Materiali ripresi dal sito attuale (dicembre 2026)

Importati in sola lettura da www.bastieriegaudiano.it (il sito online non è stato modificato):

- **Fotografie autentiche** degli ambienti e del team → `public/images/studio/*.webp` (versione 1600 px e `-sm` 800 px).
- **Video originali** dello studio → `public/media/hero.mp4` (desktop), `hero-mobile.mp4` (verticale), `studio-tour.mp4` (tour), poster `hero-poster.webp`. Audio rimosso, ottimizzati per il web.
- **Logo** → `public/brand/logo-mark.png`, `logo-full.png` (attivo in `src/components/Logo.tsx`).
- **WhatsApp** 393276139605, profili Facebook / Instagram / TikTok, **9 pubblicazioni** con link alle fonti (autori e anno da completare).

Da verificare con lo studio: consenso all'uso delle immagini in cui compaiono persone (team e pazienti), ruoli e nomi da associare ai ritratti, link mancante della pubblicazione «Split crest mandibolare».
