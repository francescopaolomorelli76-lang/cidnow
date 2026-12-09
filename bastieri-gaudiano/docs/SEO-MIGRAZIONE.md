# Migrazione SEO e redirect

Obiettivo: passare dal sito attuale al nuovo **senza perdere il posizionamento**. Il sito attuale non va modificato finché il nuovo non è approvato.

## 1. Inventario delle URL attuali (prima della pubblicazione)

1. Scarica la sitemap del sito attuale (di solito `/sitemap.xml` o `/sitemap_index.xml` su WordPress).
2. Da Google Search Console esporta le pagine con impressioni negli ultimi 16 mesi (Rendimento → Pagine).
3. Annota anche le URL con backlink (Search Console → Link).
4. Unisci gli elenchi in un foglio con due colonne: URL vecchia → URL nuova.

## 2. Corrispondenze

Nuove URL principali:

| Contenuto | Nuova URL |
|---|---|
| Home | `/` |
| Lo studio | `/il-centro` |
| Team | `/team` |
| Trattamenti | `/trattamenti` e `/trattamenti/<slug>` |
| Blog | `/blog`, `/blog/<slug>` |
| Pubblicazioni | `/pubblicazioni` |
| Contatti | `/contatti` |
| Privacy e cookie | `/privacy-policy`, `/cookie-policy` |
| Trasparenza | `/trasparenza` |

Gli articoli del blog mantengono gli stessi slug di quelli esistenti (gengivite, piorrea, ortodonzia-invisibile, ascesso-dentale, devitalizzazione-dente, faccette-dentali, dente-del-giudizio): verificare che coincidano con le URL reali e, se diverse (es. `/2024/05/gengivite/`), aggiungere un redirect.

## 3. Inserimento dei redirect

I redirect permanenti sono in `src/lib/redirects.ts`:

```ts
{ source: "/lo-studio", destination: "/il-centro", permanent: true },
{ source: "/category/:cat", destination: "/blog?categoria=:cat", permanent: true },
```

- Usa `permanent: true`: Next.js risponde con 308 (redirect permanente, equivalente al 301 per Google).
- Evita catene (A → B → C) e redirect verso pagine inesistenti.
- Le pagine senza equivalente vanno reindirizzate alla pagina più vicina per argomento, non tutte alla home.

## 4. Al momento del passaggio

- [ ] `NEXT_PUBLIC_SITE_URL` impostato sul dominio definitivo (con o senza `www`, come quello indicizzato oggi)
- [ ] Prova di tutti i redirect: `curl -sI https://dominio/lo-studio | grep -i location`
- [ ] `/sitemap.xml` e `/robots.txt` raggiungibili
- [ ] Invio della nuova sitemap in Search Console
- [ ] Profilo Google Business: verificare che sito, orari e categoria siano coerenti

## 5. Dopo il passaggio (4–8 settimane)

- Monitora in Search Console gli errori 404 e aggiungi i redirect mancanti.
- Controlla la copertura dell'indice e i Core Web Vitals.

## SEO già implementata

- Metadati unici per pagina, canonical, Open Graph e Twitter card (`src/lib/seo.ts`)
- Dati strutturati: `Dentist` (con indirizzo, coordinate, orari), `MedicalProcedure` sui trattamenti, `MedicalWebPage`/`Article` sul blog, `FAQPage`, `BreadcrumbList`
- SEO locale: «Matera» nei titoli e nei testi in modo naturale, NAP coerente (nome, indirizzo, telefono) in tutte le pagine
- Sitemap XML generata automaticamente da trattamenti e articoli pubblicati
- `robots.txt` che esclude pannello, API, pagine personali di gestione appuntamento e pagine tecniche di rendering
- Pagine generate staticamente, immagini AVIF/WebP, caricamento differito dei modelli 3D
