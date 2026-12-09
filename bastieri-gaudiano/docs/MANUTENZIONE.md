# Manutenzione e gestione quotidiana

## Pannello amministrativo (`/admin`)

| Sezione | Chi | Cosa si fa |
|---|---|---|
| Panoramica | tutti | richieste da gestire, appuntamenti del giorno, stato di email e calendario |
| Richieste di appuntamento | segreteria, admin | conferma (con data e ora), «non disponibile», annullamento, completato; nota per il paziente; cronologia |
| Calendario | segreteria, admin | vista settimanale degli appuntamenti confermati |
| Disponibilità | segreteria, admin | fasce orarie prenotabili per giorno, durata slot, preavviso minimo, giorni di chiusura |
| Orari di apertura | segreteria, admin | orari mostrati nel sito e nel footer |
| Messaggi | segreteria, admin | messaggi del modulo contatti |
| Comunicazioni | segreteria, admin | avviso in cima al sito (ferie, nuovi orari…) |
| Trattamenti, Tecnologie, Professionisti, Articoli, Pubblicazioni, FAQ, Tour virtuale | redazione, admin | contenuti del sito |
| Fotografie e media | redazione, admin | caricamento di foto, video e modelli GLB |
| Video della homepage | admin | URL del video desktop, mobile e del poster |
| Impostazioni | admin | WhatsApp, social, scheda recensioni Google, credito nel footer |
| Utenti e ruoli | admin | creazione utenti, ruoli, disattivazione, reimpostazione password |
| Registro operazioni | admin | chi ha fatto cosa e quando |
| Backup e ripristino | admin | esportazione e importazione completa in JSON |

### Ruoli

- **Amministratore**: accesso completo.
- **Segreteria**: richieste, calendario, disponibilità, orari, messaggi, comunicazioni, FAQ.
- **Redazione**: trattamenti, tecnologie, professionisti, media, articoli, pubblicazioni, FAQ, tour.

## Flusso delle prenotazioni

1. Il paziente invia una richiesta: stato **Richiesta**. Riceve un codice (es. `BG-7K2QXD`) e un link personale.
2. La segreteria verifica e **conferma** indicando data e ora, oppure segna «non disponibile» proponendo un'alternativa nella nota.
3. Il paziente riceve un'email (se le email sono configurate) e vede lo stato aggiornato nel link personale.
4. Dal link il paziente può chiedere uno spostamento o l'annullamento: lo stato diventa **Spostamento richiesto** o **Annullamento richiesto** e la segreteria decide.
5. Il giorno prima viene inviato un promemoria agli appuntamenti confermati.

Il sito **non conferma mai automaticamente** un appuntamento: anche con le disponibilità configurate, la richiesta resta in attesa finché la segreteria non la conferma.

Se le email non sono configurate, la segreteria deve contattare il paziente per telefono: il pannello lo segnala nella Panoramica.

## Contenuti

- I testi sanitari predefiniti sono **bozze da verificare**. Quando un professionista ha verificato una pagina, spunta «Contenuto verificato» nel pannello: l'avviso «in revisione» sparisce.
- Gli articoli del blog compaiono nel sito solo se «Pubblicato» è attivo.
- Formato dei testi lunghi: Markdown semplificato (`## Titolo`, `### Sottotitolo`, elenchi con `-`, `**grassetto**`, link `[testo](url)`).
- Le modifiche sono visibili nel sito subito dopo il salvataggio.

## Fotografie e video

- Usa **solo fotografie e video autentici dello studio**, con le liberatorie delle persone riconoscibili.
- Foto: JPG o WebP, lato lungo 2000 px, meno di 1 MB. Next.js genera in automatico le versioni AVIF/WebP ridimensionate.
- Video della homepage: MP4 (H.264) o WebM, 8–20 secondi, senza audio, 1920×1080 (più una versione verticale 1080×1920 per smartphone), idealmente sotto 8 MB, con inizio e fine raccordati per un loop senza scatti. Una compressione con ffmpeg:
  `ffmpeg -i originale.mov -an -vf "scale=1920:-2" -c:v libx264 -crf 26 -preset slow -movflags +faststart hero.mp4`
- La registrazione dello schermo del sito attuale **non** va usata come video definitivo.
- Panoramiche del tour: immagini equirettangolari 2:1 (es. 6000×3000) scattate con fotocamera 360°.

## Backup

- **Dal pannello**: Backup e ripristino → Scarica backup (JSON con contenuti, impostazioni, richieste, utenti e registro). Contiene dati personali: conservalo cifrato e con accesso limitato.
- **Supabase**: il piano gratuito non include backup automatici giornalieri ripristinabili; esegui un'esportazione dal pannello almeno una volta a settimana, oppure abilita i backup del piano a pagamento (previa autorizzazione).
- **Media**: i file caricati sono nel bucket Supabase `media` (o in `public/uploads/` su VPS): includili nel backup.
- **Codice**: il repository Git e l'archivio ZIP consegnato sono una copia completa e indipendente del progetto.

### Ripristino

Pannello → Backup e ripristino → seleziona il file. Le collezioni contenute nel file sostituiscono quelle attuali; l'operazione viene registrata.

### Accesso di emergenza

Se nessun amministratore riesce più ad accedere:

1. Calcola un nuovo hash: `npm run admin:hash -- "NuovaPasswordLunga!"`
2. Sostituisci il campo `passwordHash` dell'utente nel database (tabella `documents`, collezione `users`) o in `data/users.json`.

## Aggiornamenti tecnici

- Ogni 3–6 mesi: `npm outdated`, aggiorna le dipendenze minori, poi `npm run typecheck && npm run build` e prova prenotazione e pannello.
- Controlla `npm audit` e applica le correzioni di sicurezza.
- Dopo modifiche ai modelli 3D rigenera le immagini statiche: avvia il sito e lancia `npm run render:3d`.

## Controlli periodici

- Mensile: richieste rimaste in stato «Richiesta», messaggi non letti, registro operazioni.
- Trimestrale: orari, team, prezzi o convenzioni citati, validità delle informazioni obbligatorie (direttore sanitario, polizza).
- Annuale: revisione dei testi sanitari, di privacy policy e cookie policy.
