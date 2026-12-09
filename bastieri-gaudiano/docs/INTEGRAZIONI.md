# Integrazioni

Tutte le integrazioni sono **facoltative e spente per impostazione predefinita**. Si attivano impostando le variabili d'ambiente. Prima di attivare un servizio verificare costi e condizioni e ottenere l'autorizzazione.

## Calendario dello studio

### Feed iCalendar (sola lettura, già pronto)

1. Imposta `CALENDAR_FEED_TOKEN` con una stringa lunga e casuale.
2. Sottoscrivi l'indirizzo `https://dominio/api/calendar?key=<TOKEN>` in Google Calendar («Altri calendari → Da URL»), Apple Calendar o Outlook.
3. Il calendario mostra gli appuntamenti **confermati** (codice, iniziale del cognome, trattamento), con aggiornamento periodico deciso dall'applicazione di calendario.

Chi conosce il token può vedere gli appuntamenti: non condividerlo e cambiarlo se compromesso.

### Integrazione bidirezionale con il gestionale

Se il gestionale dello studio offre API (es. per leggere le agende e scrivere gli appuntamenti), il punto di aggancio è:

- **lettura disponibilità**: `src/lib/booking-shared.ts` → `availableSlots()` e la route `src/app/api/booking/slots/route.ts`: oggi gli slot derivano dalle fasce impostate nel pannello meno gli appuntamenti confermati; si può sostituire con una chiamata al gestionale;
- **scrittura**: `src/app/api/admin/bookings/[id]/route.ts`, al momento della conferma da parte della segreteria.

Le credenziali del gestionale vanno solo in variabili d'ambiente lato server.

## Email (Resend)

1. Crea un account su resend.com (piano gratuito: 3.000 email/mese) e verifica il dominio dello studio (record DNS SPF/DKIM).
2. Imposta `RESEND_API_KEY`, `EMAIL_FROM` (es. `Bastieri & Gaudiano <prenotazioni@dominio.it>`) e `STAFF_NOTIFICATION_EMAIL` (casella della segreteria).

Email inviate: ricezione della richiesta, cambio di stato (confermato, non disponibile, annullato), promemoria del giorno prima, avviso alla segreteria per nuove richieste e per richieste di spostamento o annullamento.

Senza configurazione le email non partono: il testo viene solo scritto nei log del server e la segreteria contatta il paziente per telefono.

Per usare un altro fornitore (SMTP, Brevo, Postmark…) basta modificare la funzione `send()` in `src/lib/notify.ts`.

## Promemoria

`/api/cron/reminders` invia i promemoria per gli appuntamenti confermati del giorno successivo. Va chiamato una volta al giorno con `Authorization: Bearer <CRON_SECRET>` (su Vercel è già configurato in `vercel.json`).

## Recensioni Google

Le recensioni vengono mostrate **solo** tramite l'API ufficiale Google Places (New):

1. In Google Cloud crea un progetto, abilita «Places API (New)» e crea una chiave limitata a quell'API.
2. Trova il Place ID dello studio (Place ID Finder di Google).
3. Imposta `GOOGLE_PLACES_API_KEY` e `GOOGLE_PLACE_ID`.

La chiave resta sul server; le recensioni vengono richieste al massimo ogni 6 ore. L'API restituisce fino a 5 recensioni con valutazione media e numero totale, che il sito mostra con attribuzione a Google e link alla scheda. Google prevede un credito mensile gratuito, ma l'API richiede un account di fatturazione: **attivarla solo previa autorizzazione**.

Senza configurazione il sito mostra solo il pulsante per leggere e scrivere recensioni su Google (link impostabile nel pannello). Nessuna recensione viene mai inventata o copiata a mano.

## WhatsApp

Inserisci il numero (formato internazionale, es. `393331234567`) in Pannello → Impostazioni. Il pulsante apre una chat con un messaggio precompilato (link `wa.me`, nessuna integrazione a pagamento). Senza numero, i pulsanti WhatsApp rimandano alla chiamata.

## Google Maps

La mappa incorporata si carica **solo dopo il consenso** ai contenuti di terze parti. Il link «Indicazioni stradali» apre Google Maps con la destinazione già impostata.

## Statistiche

Non sono installati strumenti di analisi. Se servono, preferire soluzioni senza cookie e con server UE (es. Plausible, Matomo self-hosted), aggiornare la cookie policy e, se necessario, il banner del consenso.
