# Sicurezza e privacy

## Misure implementate

### Trasporto e intestazioni
- HTTPS obbligatorio in produzione con HSTS (`Strict-Transport-Security`, 2 anni).
- Content Security Policy restrittiva: script, stili e connessioni solo dal dominio; frame solo per Google Maps e YouTube (dominio senza cookie); nessun `object`, `base-uri` limitato.
- `X-Content-Type-Options: nosniff`, `X-Frame-Options: DENY`, `Referrer-Policy: strict-origin-when-cross-origin`, `Permissions-Policy` (fotocamera, microfono e geolocalizzazione disattivati), `Cross-Origin-Opener-Policy`.
- Configurazione in `next.config.ts`.

### Autenticazione del pannello
- Password con hash **scrypt** e salt casuale; minimo 12 caratteri.
- Sessione in cookie `httpOnly`, `Secure`, `SameSite=Strict`, firmato con HMAC-SHA256 (`SESSION_SECRET`), durata 8 ore.
- Limite ai tentativi di accesso per IP e per account; ritardo sugli errori; tempi di risposta uguali per account esistenti e inesistenti.
- Utenti disattivabili; un amministratore non può ridurre i propri permessi.
- Ruoli e permessi verificati **sul server** a ogni richiesta (`src/lib/auth.ts`, `src/lib/api.ts`).

### Protezione delle richieste
- Controllo dell'origine (Origin / Sec-Fetch-Site) su tutte le operazioni di scrittura contro CSRF.
- Validazione degli input con schemi zod e limiti di lunghezza.
- Anti-spam sui moduli pubblici: campo esca nascosto, tempo minimo di compilazione, limite di invii per IP.
- Caricamento file solo per utenti autorizzati, con lista di tipi consentiti e dimensione massima.
- Nessun HTML inserito dagli utenti viene eseguito: i testi sono resi con un Markdown limitato e con escape.

### Dati e chiavi
- **Nessuna chiave nel codice o nel browser**: tutte le chiavi (Supabase, Resend, Google) sono variabili d'ambiente lette solo sul server (`import "server-only"`). Le sole variabili pubbliche sono `NEXT_PUBLIC_SITE_URL` e il flag dell'anteprima.
- Supabase con Row Level Security attiva e senza policy pubbliche: solo il server, con la service role key, legge e scrive.
- Il link personale di gestione dell'appuntamento usa un token casuale di 192 bit; la pagina non è indicizzata e mostra solo i dati essenziali (nome, trattamento, data).
- Registro delle operazioni del pannello (utente, azione, oggetto, IP, data).
- Backup esportabile e ripristinabile solo dall'amministratore.

### Dati sanitari
- I moduli raccolgono solo i dati strettamente necessari (nome, telefono, email, trattamento di interesse, preferenza di data).
- **Nessun caricamento di documenti clinici** (radiografie, referti) dal sito pubblico. I campi note avvisano di non inserire informazioni sanitarie.
- L'assistente digitale funziona senza servizi esterni (regole locali): nessun messaggio dei pazienti viene inviato a terzi; non formula diagnosi né consiglia farmaci e, per le urgenze, rimanda al 112 o allo studio.

### Privacy e cookie
- Nessun cookie di profilazione o di analisi.
- Banner del consenso conforme alle Linee guida del Garante (2021): «Rifiuta» e «Accetta» allo stesso livello, scelta granulare, revoca dal footer («Preferenze cookie»).
- Google Maps caricato solo dopo il consenso.

## Da fare in produzione

- [ ] `SESSION_SECRET` nuovo e casuale (mai riutilizzare quello di sviluppo)
- [ ] Rimuovere `ADMIN_PASSWORD` dopo il primo accesso
- [ ] Account personali per ogni operatore (niente credenziali condivise)
- [ ] Autenticazione a due fattori sugli account di hosting, Supabase, dominio e GitHub
- [ ] Backup settimanale cifrato
- [ ] Definire i tempi di conservazione di richieste e messaggi ed eliminarli periodicamente
- [ ] DPIA / valutazione del rischio con il consulente privacy, se richiesta
- [ ] `npm audit` periodico

## Segnalazione di problemi

In caso di sospetto accesso non autorizzato: disattivare gli utenti coinvolti, cambiare `SESSION_SECRET` (invalida tutte le sessioni), ruotare le chiavi dei servizi, consultare il registro operazioni e valutare con il titolare la notifica al Garante entro 72 ore (art. 33 GDPR).
