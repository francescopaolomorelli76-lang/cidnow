/**
 * Articoli del blog — bozze iniziali.
 * I titoli corrispondono agli articoli visibili sul sito attuale. I testi qui
 * presenti sono nuove bozze informative: prima della pubblicazione vanno
 * sostituiti con i contenuti originali autorizzati (migrazione) oppure
 * revisionati e approvati dallo studio (campo `reviewed`).
 * Formato `body`: Markdown semplificato (## titolo, ### sottotitolo, - elenco, paragrafi).
 */
export type Post = {
  id: string;
  slug: string;
  title: string;
  category: string;
  excerpt: string;
  body: string;
  model: import("./treatments").ModelVariant;
  author: string;
  publishedAt: string;
  updatedAt: string;
  references: string[];
  reviewed: boolean;
  published: boolean;
  legacyPath?: string;
};

const REF_MIN = "Ministero della Salute — Raccomandazioni cliniche in odontostomatologia (verificare edizione vigente)";

const P = (p: Omit<Post, "id" | "reviewed" | "published" | "author"> & { author?: string }): Post => ({
  author: "Redazione Centro Bastieri & Gaudiano",
  ...p,
  id: p.slug,
  reviewed: false,
  published: true,
});

export const DEFAULT_POSTS: Post[] = [
  P({
    slug: "gengivite",
    title: "Gengivite: come riconoscerla, curarla e prevenirla",
    category: "Gengivite",
    excerpt: "La gengivite è un'infiammazione delle gengive causata principalmente dall'accumulo di placca. Ecco i segnali da non sottovalutare.",
    model: "gingivitis",
    publishedAt: "2025-03-10",
    updatedAt: "2026-12-01",
    references: [REF_MIN],
    body: `## Che cos'è la gengivite
La gengivite è un'infiammazione del tessuto gengivale. Nella maggior parte dei casi è legata all'accumulo di placca batterica lungo il margine tra dente e gengiva.

## I segnali più comuni
- Gengive arrossate o gonfie
- Sanguinamento durante lo spazzolamento o l'uso del filo
- Alitosi
- Sensazione di fastidio al margine gengivale

## Perché non va trascurata
In genere la gengivite è reversibile. Se però l'infiammazione persiste, in alcune persone può evolvere in parodontite, che coinvolge anche l'osso di sostegno del dente.

## Come si tratta
Il primo passo è una visita, seguita dall'igiene orale professionale per rimuovere placca e tartaro. Il professionista indica poi le tecniche di igiene domiciliare più adatte e la frequenza dei controlli.

## Prevenzione quotidiana
- Spazzolare i denti con cura almeno due volte al giorno
- Pulire gli spazi tra i denti con filo o scovolino
- Evitare il fumo
- Rispettare i richiami di igiene professionale

Questo articolo ha finalità informative e non sostituisce la visita odontoiatrica.`,
  }),
  P({
    slug: "piorrea",
    title: "Piorrea: cause, sintomi, cure e prevenzione per salvare le gengive",
    category: "Piorrea",
    excerpt: "La piorrea, nota anche come parodontite, colpisce i tessuti che sostengono il dente. Riconoscerla presto fa la differenza.",
    model: "perio",
    publishedAt: "2025-04-02",
    updatedAt: "2026-12-01",
    references: [REF_MIN],
    body: `## Piorrea o parodontite?
"Piorrea" è il termine comune con cui si indica la parodontite: una malattia infiammatoria cronica dei tessuti di sostegno del dente (gengiva, legamento parodontale e osso alveolare).

## Cause e fattori di rischio
- Placca batterica e tartaro
- Fumo
- Familiarità
- Alcune condizioni generali, come il diabete non compensato

## Sintomi
Nelle fasi iniziali può dare pochi segnali. Con il tempo possono comparire sanguinamento, recessioni gengivali, sensibilità, alitosi e, nei casi avanzati, mobilità dei denti.

## Come si cura
La terapia parte dalla cartella parodontale, prosegue con la rimozione di placca e tartaro anche sotto gengiva e con l'insegnamento di un'igiene domiciliare efficace. Il professionista valuta poi se siano necessari ulteriori trattamenti.

## Il mantenimento
La parodontite richiede controlli regolari nel tempo: la frequenza dei richiami viene stabilita in base alla situazione di ciascun paziente.

Questo articolo ha finalità informative e non sostituisce la visita odontoiatrica.`,
  }),
  P({
    slug: "ortodonzia-invisibile",
    title: "Ortodonzia invisibile: come funziona e perché sceglierla",
    category: "Ortodonzia Invisibile",
    excerpt: "Gli allineatori trasparenti spostano i denti in modo graduale e discreto. Come funzionano e per chi sono indicati.",
    model: "aligner",
    publishedAt: "2025-05-15",
    updatedAt: "2026-12-01",
    references: [],
    body: `## Come funzionano gli allineatori
L'ortodonzia invisibile utilizza una sequenza di mascherine trasparenti realizzate su misura. Ogni mascherina applica forze leggere e controllate che, nel tempo, spostano i denti secondo un piano definito dal professionista.

## Il percorso
### Visita e scansione
Si parte da una visita ortodontica e da una scansione digitale delle arcate.
### Pianificazione
Il professionista pianifica i movimenti e mostra una simulazione a scopo illustrativo.
### Trattamento
Gli allineatori vengono sostituiti secondo il calendario stabilito, con controlli periodici.
### Contenzione
A fine trattamento si utilizza una contenzione per stabilizzare la posizione dei denti.

## Vantaggi
- Discrezione
- Rimovibilità per mangiare e lavare i denti
- Igiene orale più semplice rispetto agli apparecchi fissi

## Cosa richiede
Gli allineatori funzionano solo se indossati con costanza per il tempo indicato. Non tutti i casi sono trattabili con questa tecnica: lo si valuta in visita.

Questo articolo ha finalità informative e non sostituisce la visita odontoiatrica.`,
  }),
  P({
    slug: "ascesso-dentale",
    title: "Ascesso dentale: sintomi, cause e trattamenti urgenti",
    category: "Ascesso Dentale",
    excerpt: "Un ascesso dentale può trasformare una giornata normale in un'urgenza. Ecco come riconoscerlo e cosa fare.",
    model: "abscess",
    publishedAt: "2025-06-20",
    updatedAt: "2026-12-01",
    references: [REF_MIN],
    body: `## Che cos'è un ascesso
L'ascesso dentale è una raccolta di pus causata da un'infezione batterica. Può formarsi all'apice della radice (ascesso periapicale) o nei tessuti parodontali.

## Sintomi frequenti
- Dolore intenso e pulsante
- Gonfiore della gengiva o del viso
- Sensibilità alla masticazione
- In alcuni casi febbre e malessere

## Cause
Le cause più comuni sono carie profonde non trattate, traumi e malattia parodontale.

## Cosa fare
Un ascesso richiede una valutazione odontoiatrica tempestiva: contatta lo studio. Se compaiono gonfiore che si estende rapidamente, difficoltà a deglutire o a respirare, rivolgiti subito al pronto soccorso o chiama il 112.

## Il trattamento
Il professionista individua la causa e imposta la terapia più adatta, che può comprendere il drenaggio, la terapia canalare o, quando il dente non è recuperabile, l'estrazione. Eventuali farmaci vengono prescritti solo dal medico o dall'odontoiatra.

Questo articolo ha finalità informative e non sostituisce la visita odontoiatrica.`,
  }),
  P({
    slug: "devitalizzazione-dente",
    title: "Devitalizzazione dente: cos'è, quando serve e come si esegue",
    category: "Devitalizzazione Dente",
    excerpt: "La devitalizzazione del dente è un trattamento che permette di conservare un dente con la polpa compromessa.",
    model: "endo",
    publishedAt: "2025-07-08",
    updatedAt: "2026-12-01",
    references: [REF_MIN],
    body: `## Cos'è la devitalizzazione
La devitalizzazione, o terapia endodontica, consiste nella rimozione della polpa infiammata o infetta dall'interno del dente, nella pulizia dei canali radicolari e nella loro sigillatura.

## Quando serve
- Carie profonde che hanno raggiunto la polpa
- Pulpite irreversibile
- Necrosi della polpa
- Traumi dentali

## Come si esegue
1. Anestesia locale e isolamento del dente con la diga
2. Apertura di un accesso alla camera pulpare
3. Sagomatura e detersione dei canali
4. Otturazione tridimensionale dei canali
5. Restauro del dente, a volte con una corona

## Dopo il trattamento
Un lieve fastidio nei giorni successivi è possibile. È importante completare il restauro definitivo come indicato, per proteggere il dente nel tempo.

Questo articolo ha finalità informative e non sostituisce la visita odontoiatrica.`,
  }),
  P({
    slug: "faccette-dentali",
    title: "Faccette dentali: vantaggi, procedure e manutenzione per un sorriso perfetto",
    category: "Faccette Dentali",
    excerpt: "Le faccette dentali sono sottili lamine che migliorano forma e colore dei denti anteriori. Come si applicano e come si curano.",
    model: "veneer",
    publishedAt: "2025-09-12",
    updatedAt: "2026-12-01",
    references: [],
    body: `## Cosa sono le faccette
Le faccette sono sottili lamine in ceramica o composito che vengono applicate sulla superficie visibile dei denti anteriori.

## Quando si valutano
- Discromie non risolvibili con lo sbiancamento
- Denti usurati o con piccole fratture
- Lievi difetti di forma o spazi

## La procedura
Si parte da un progetto del sorriso condiviso con il paziente. Quando necessario lo smalto viene preparato in modo molto conservativo, quindi le faccette vengono realizzate su misura e cementate con tecnica adesiva.

## Manutenzione
- Igiene quotidiana accurata
- Controlli periodici
- Attenzione ad abitudini come mordere oggetti duri
- Eventuale bite notturno se indicato dal professionista

## Aspettative realistiche
Il risultato dipende dalla situazione di partenza: il professionista illustra in visita possibilità e limiti del trattamento.

Questo articolo ha finalità informative e non sostituisce la visita odontoiatrica.`,
  }),
  P({
    slug: "dente-del-giudizio",
    title: "Estrazione dente del giudizio: quando farla e come prepararsi",
    category: "Dente Del Giudizio",
    excerpt: "L'estrazione del dente del giudizio è un intervento frequente in odontoiatria, necessario quando questi molari causano problemi.",
    model: "wisdom",
    publishedAt: "2025-10-30",
    updatedAt: "2026-12-01",
    references: [],
    body: `## I denti del giudizio
I terzi molari, detti denti del giudizio, sono gli ultimi denti a erompere, in genere tra l'adolescenza e l'età adulta. Spesso non trovano spazio sufficiente e restano inclusi o parzialmente erotti.

## Quando si valuta l'estrazione
- Infiammazioni ricorrenti della gengiva che li ricopre (pericoronite)
- Carie del dente del giudizio o del dente vicino
- Cisti o altre lesioni
- Esigenze ortodontiche o protesiche

## Come prepararsi
- Esami radiografici indicati dal professionista
- Comunicare farmaci assunti e condizioni di salute
- Organizzare un rientro a casa tranquillo

## Dopo l'intervento
Gonfiore e fastidio nei giorni successivi sono possibili. Segui con attenzione le istruzioni scritte fornite dallo studio e contatta lo studio in caso di dubbi.

Questo articolo ha finalità informative e non sostituisce la visita odontoiatrica.`,
  }),
];
