/**
 * Contenuti predefiniti dei trattamenti.
 * Testi informativi di carattere generale, scritti per la bozza del sito.
 * ⚠️ Devono essere verificati e approvati dai professionisti dello studio
 * prima della pubblicazione (campo `reviewed`). Non costituiscono diagnosi
 * né promessa di risultato: ogni piano di cura è definito dopo una visita.
 * Dal pannello amministrativo i contenuti si modificano senza toccare il codice.
 */
export type ModelVariant =
  | "arch"
  | "anatomy"
  | "implant"
  | "prosthesis"
  | "crown"
  | "veneer"
  | "aligner"
  | "endo"
  | "caries"
  | "perio"
  | "gingivitis"
  | "abscess"
  | "wisdom"
  | "hygiene"
  | "whitening";

export type Treatment = {
  id: string;
  slug: string;
  title: string;
  category: "Prevenzione" | "Conservativa" | "Chirurgia" | "Estetica" | "Ortodonzia" | "Protesi" | "Parodontologia";
  short: string;
  intro: string;
  indications: string[];
  phases: { title: string; text: string }[];
  faqs: { q: string; a: string }[];
  model: ModelVariant;
  relatedPosts?: string[];
  seoTitle: string;
  seoDescription: string;
  reviewed: boolean;
  order: number;
};

const T = (t: Omit<Treatment, "id" | "reviewed">): Treatment => ({ ...t, id: t.slug, reviewed: false });

export const DEFAULT_TREATMENTS: Treatment[] = [
  T({
    slug: "igiene-orale",
    order: 1,
    title: "Igiene orale professionale",
    category: "Prevenzione",
    short: "Pulizia professionale e controlli periodici per mantenere denti e gengive in salute nel tempo.",
    intro:
      "L'igiene orale professionale rimuove placca e tartaro che lo spazzolino non riesce a raggiungere. Insieme ai controlli periodici è il modo più semplice per prevenire carie e malattie gengivali e per intercettare per tempo eventuali problemi.",
    indications: [
      "Controllo periodico secondo la frequenza indicata dal professionista",
      "Presenza di tartaro o macchie superficiali",
      "Gengive che sanguinano durante lo spazzolamento",
      "Prima e dopo trattamenti ortodontici, implantari o protesici",
    ],
    phases: [
      { title: "Valutazione", text: "Controllo dello stato di denti e gengive e, se necessario, rilevazione dei sondaggi parodontali." },
      { title: "Detartrasi", text: "Rimozione del tartaro sopra e sotto il margine gengivale con strumenti a ultrasuoni e manuali." },
      { title: "Lucidatura", text: "Rimozione delle macchie superficiali e lucidatura delle superfici per rendere più difficile il nuovo accumulo di placca." },
      { title: "Istruzioni a domicilio", text: "Indicazioni personalizzate su spazzolino, filo, scovolini e frequenza dei richiami." },
    ],
    faqs: [
      { q: "La pulizia dei denti è dolorosa?", a: "Di norma è ben tollerata. In caso di sensibilità è possibile valutare con il professionista soluzioni per rendere la seduta più confortevole." },
      { q: "Ogni quanto va fatta?", a: "La frequenza dipende dalla situazione di ciascun paziente e viene indicata dal professionista dopo la visita." },
    ],
    model: "hygiene",
    seoTitle: "Igiene orale professionale a Matera",
    seoDescription: "Pulizia dei denti, detartrasi e prevenzione al Centro Bastieri & Gaudiano di Matera. Prenota un controllo.",
  }),
  T({
    slug: "sbiancamento-dentale",
    order: 2,
    title: "Sbiancamento dentale",
    category: "Estetica",
    short: "Trattamento estetico per schiarire il colore dei denti, eseguito sotto controllo professionale.",
    intro:
      "Lo sbiancamento dentale è un trattamento estetico che schiarisce il colore naturale dei denti mediante gel specifici. Va preceduto da una visita, per verificare che denti e gengive siano sani e che il trattamento sia indicato.",
    indications: [
      "Denti naturalmente scuri o ingialliti",
      "Discromie dovute ad alimentazione o fumo",
      "Desiderio di uniformare il colore prima di un trattamento estetico",
    ],
    phases: [
      { title: "Visita e colore di partenza", text: "Controllo clinico, igiene professionale se necessaria e registrazione del colore iniziale." },
      { title: "Protezione delle gengive", text: "Isolamento dei tessuti molli per applicare il gel solo sullo smalto." },
      { title: "Applicazione del gel", text: "Il gel sbiancante viene applicato secondo il protocollo scelto, in studio o con mascherine domiciliari." },
      { title: "Controllo e mantenimento", text: "Verifica del risultato e consigli per mantenerlo nel tempo." },
    ],
    faqs: [
      { q: "Lo sbiancamento rovina lo smalto?", a: "Eseguito con prodotti e protocolli professionali e sotto controllo, è considerato un trattamento sicuro. Una sensibilità temporanea è possibile." },
      { q: "Funziona anche su otturazioni e corone?", a: "No, il gel agisce sui tessuti naturali del dente. Eventuali restauri vanno valutati a parte." },
    ],
    model: "whitening",
    seoTitle: "Sbiancamento dentale a Matera",
    seoDescription: "Sbiancamento dei denti professionale, sicuro e personalizzato al Centro Bastieri & Gaudiano di Matera.",
  }),
  T({
    slug: "conservativa-carie",
    order: 3,
    title: "Conservativa e cura della carie",
    category: "Conservativa",
    short: "Diagnosi e trattamento della carie con restauri estetici che conservano il più possibile il dente naturale.",
    intro:
      "La carie è un processo che demineralizza smalto e dentina. Se intercettata presto può essere curata con un restauro (otturazione) in materiale composito del colore del dente, conservando la maggior parte della struttura sana.",
    indications: [
      "Carie individuate durante la visita o con le radiografie",
      "Otturazioni vecchie, infiltrate o fratturate",
      "Piccole fratture dello smalto",
    ],
    phases: [
      { title: "Diagnosi", text: "Esame clinico ed eventuali radiografie per valutare estensione e profondità della carie." },
      { title: "Anestesia locale", text: "Quando necessaria, per lavorare in modo confortevole." },
      { title: "Rimozione del tessuto cariato", text: "Si elimina solo la parte compromessa, preservando il tessuto sano." },
      { title: "Restauro", text: "Ricostruzione a strati con composito del colore del dente e rifinitura dell'occlusione." },
    ],
    faqs: [
      { q: "Una carie può guarire da sola?", a: "Una carie che ha formato una cavità non regredisce. Le lesioni iniziali dello smalto vanno invece monitorate e trattate secondo indicazione del professionista." },
      { q: "Cosa succede se non la curo?", a: "La carie può progredire fino alla polpa, rendendo necessarie cure più complesse come la devitalizzazione." },
    ],
    model: "caries",
    seoTitle: "Cura della carie e otturazioni estetiche a Matera",
    seoDescription: "Conservativa e restauri estetici in composito al Centro Bastieri & Gaudiano di Matera.",
  }),
  T({
    slug: "endodonzia",
    order: 4,
    title: "Endodonzia e devitalizzazione",
    category: "Conservativa",
    short: "Terapia dei canali radicolari per trattare la polpa infiammata o infetta e conservare il dente.",
    intro:
      "Quando la polpa — il tessuto interno che contiene nervi e vasi — è infiammata o infetta, la terapia endodontica (devitalizzazione) permette di pulire, sagomare e sigillare i canali radicolari, conservando il dente nella bocca.",
    indications: [
      "Pulpite irreversibile, spesso associata a dolore persistente",
      "Necrosi della polpa o lesioni all'apice della radice",
      "Carie profonde o traumi che hanno coinvolto la polpa",
    ],
    phases: [
      { title: "Diagnosi radiografica", text: "Valutazione della forma e del numero dei canali." },
      { title: "Isolamento e accesso", text: "Isolamento con diga e apertura di una piccola cavità per raggiungere la camera pulpare." },
      { title: "Sagomatura e detersione", text: "Pulizia dei canali con strumenti dedicati e soluzioni irriganti." },
      { title: "Otturazione dei canali", text: "Sigillatura tridimensionale e successivo restauro del dente, a volte con una corona." },
    ],
    faqs: [
      { q: "La devitalizzazione fa male?", a: "Si esegue in anestesia locale. Nei giorni successivi può esserci un fastidio transitorio, che il professionista spiegherà come gestire." },
      { q: "Un dente devitalizzato dura?", a: "Un dente correttamente trattato e restaurato può rimanere in bocca a lungo, con controlli periodici." },
    ],
    model: "endo",
    relatedPosts: ["devitalizzazione-dente", "ascesso-dentale"],
    seoTitle: "Endodonzia e devitalizzazione a Matera",
    seoDescription: "Terapia canalare per conservare il dente naturale al Centro Bastieri & Gaudiano di Matera.",
  }),
  T({
    slug: "parodontologia",
    order: 5,
    title: "Parodontologia: gengivite e parodontite",
    category: "Parodontologia",
    short: "Prevenzione e cura delle malattie delle gengive e dei tessuti di sostegno del dente.",
    intro:
      "La gengivite è un'infiammazione delle gengive, spesso legata alla placca e generalmente reversibile. Se trascurata può evolvere in parodontite (comunemente detta piorrea), che coinvolge osso e legamenti di sostegno del dente.",
    indications: [
      "Gengive arrossate, gonfie o che sanguinano",
      "Alitosi persistente",
      "Recessioni gengivali o denti che si muovono",
      "Familiarità per la malattia parodontale",
    ],
    phases: [
      { title: "Cartella parodontale", text: "Misurazione delle tasche gengivali e valutazione radiografica dell'osso." },
      { title: "Terapia causale", text: "Rimozione di placca e tartaro sopra e sotto gengiva e istruzioni di igiene personalizzate." },
      { title: "Rivalutazione", text: "Controllo della risposta dei tessuti dopo alcune settimane." },
      { title: "Mantenimento", text: "Richiami periodici con frequenza definita dal professionista." },
    ],
    faqs: [
      { q: "La parodontite si può curare?", a: "La malattia può essere tenuta sotto controllo con terapia e mantenimento regolare; i tessuti già persi non sempre si recuperano. Lo valuta il professionista." },
      { q: "Il fumo incide?", a: "Il fumo è riconosciuto come uno dei principali fattori di rischio per la malattia parodontale." },
    ],
    model: "perio",
    relatedPosts: ["gengivite", "piorrea"],
    seoTitle: "Gengivite e parodontite (piorrea) a Matera",
    seoDescription: "Diagnosi e cura delle malattie gengivali al Centro Bastieri & Gaudiano di Matera.",
  }),
  T({
    slug: "implantologia",
    order: 6,
    title: "Implantologia avanzata",
    category: "Chirurgia",
    short: "Sostituzione dei denti mancanti con impianti in titanio e corone su misura.",
    intro:
      "Un impianto dentale è una piccola vite in titanio biocompatibile inserita nell'osso, che sostituisce la radice del dente mancante. Dopo il periodo di integrazione, sull'impianto viene fissata una corona o una protesi.",
    indications: [
      "Uno o più denti mancanti",
      "Protesi mobili poco stabili",
      "Alternativa a un ponte che richiederebbe di limare denti sani",
    ],
    phases: [
      { title: "Diagnosi e TAC 3D", text: "Studio della quantità e qualità dell'osso e pianificazione della posizione dell'impianto." },
      { title: "Inserimento dell'impianto", text: "Intervento in anestesia locale per posizionare l'impianto nell'osso." },
      { title: "Osteointegrazione", text: "Periodo di guarigione in cui l'osso si integra con la superficie dell'impianto." },
      { title: "Protesi definitiva", text: "Applicazione del moncone e della corona realizzata su misura." },
    ],
    faqs: [
      { q: "Tutti possono mettere un impianto?", a: "L'idoneità dipende da condizioni generali, quantità di osso e abitudini (come il fumo): lo stabilisce il professionista dopo visita ed esami." },
      { q: "Quanto dura un impianto?", a: "La durata dipende da molti fattori, tra cui igiene domiciliare e controlli regolari. Non è possibile garantire una durata a priori." },
    ],
    model: "implant",
    seoTitle: "Impianti dentali a Matera",
    seoDescription: "Implantologia con pianificazione 3D al Centro Bastieri & Gaudiano di Matera. Richiedi una visita.",
  }),
  T({
    slug: "protesi-dentali",
    order: 7,
    title: "Protesi dentali",
    category: "Protesi",
    short: "Protesi fisse e mobili per ripristinare masticazione, fonetica ed estetica.",
    intro:
      "Le protesi dentali sostituiscono denti mancanti o molto compromessi. Possono essere fisse (corone, ponti, protesi su impianti) o mobili (totali o parziali), scelte in base alla situazione clinica e alle esigenze del paziente.",
    indications: [
      "Edentulia parziale o totale",
      "Denti molto distrutti non recuperabili con un restauro",
      "Protesi esistenti usurate o poco stabili",
    ],
    phases: [
      { title: "Valutazione", text: "Visita, esami radiografici e scelta della soluzione protesica." },
      { title: "Impronte", text: "Impronte tradizionali o digitali con scanner intraorale." },
      { title: "Prove", text: "Verifica di forma, colore e occlusione." },
      { title: "Consegna e controlli", text: "Applicazione della protesi e controlli di adattamento." },
    ],
    faqs: [
      { q: "Meglio una protesi fissa o mobile?", a: "Dipende da numero e posizione dei denti mancanti, dall'osso disponibile e dalle esigenze del paziente: si decide insieme dopo la visita." },
    ],
    model: "prosthesis",
    seoTitle: "Protesi dentali fisse e mobili a Matera",
    seoDescription: "Protesi dentali su misura, fisse e mobili, al Centro Bastieri & Gaudiano di Matera.",
  }),
  T({
    slug: "corone-dentali",
    order: 8,
    title: "Corone dentali",
    category: "Protesi",
    short: "Corone in ceramica o zirconia per proteggere e ricostruire denti indeboliti.",
    intro:
      "La corona è un \"rivestimento\" che ricopre completamente il dente, restituendogli forma, resistenza ed estetica. È spesso indicata dopo una devitalizzazione o quando il dente ha perso molta struttura.",
    indications: [
      "Denti devitalizzati o molto ricostruiti",
      "Fratture estese",
      "Corone vecchie da sostituire",
      "Elemento su impianto",
    ],
    phases: [
      { title: "Preparazione", text: "Il dente viene modellato per accogliere la corona." },
      { title: "Impronta digitale", text: "Scansione intraorale e scelta del colore." },
      { title: "Provvisorio", text: "Una corona temporanea protegge il dente durante la realizzazione." },
      { title: "Cementazione", text: "Applicazione della corona definitiva e controllo del morso." },
    ],
    faqs: [
      { q: "Che materiale si usa?", a: "Ceramica, zirconia o altri materiali, scelti in base alla posizione del dente e alle esigenze estetiche e funzionali." },
    ],
    model: "crown",
    seoTitle: "Corone dentali in ceramica e zirconia a Matera",
    seoDescription: "Corone dentali su misura al Centro Bastieri & Gaudiano di Matera.",
  }),
  T({
    slug: "faccette-estetiche",
    order: 9,
    title: "Faccette estetiche",
    category: "Estetica",
    short: "Sottili lamine in ceramica o composito per migliorare forma e colore dei denti anteriori.",
    intro:
      "Le faccette sono sottili lamine applicate sulla superficie anteriore dei denti per correggerne forma, colore o piccoli difetti. Richiedono una valutazione accurata per verificare che siano la soluzione più adatta.",
    indications: [
      "Discromie non risolvibili con lo sbiancamento",
      "Denti piccoli, usurati o con piccole fratture",
      "Lievi irregolarità di forma o spazi tra i denti",
    ],
    phases: [
      { title: "Progetto del sorriso", text: "Fotografie, scansioni e progettazione condivisa del risultato atteso." },
      { title: "Preparazione minima", text: "Quando necessaria, preparazione molto conservativa dello smalto." },
      { title: "Realizzazione", text: "Le faccette vengono prodotte su misura." },
      { title: "Applicazione", text: "Cementazione adesiva e rifinitura." },
    ],
    faqs: [
      { q: "Le faccette si staccano?", a: "Con una corretta cementazione e abitudini adeguate sono stabili; vanno comunque controllate periodicamente." },
    ],
    model: "veneer",
    relatedPosts: ["faccette-dentali"],
    seoTitle: "Faccette dentali estetiche a Matera",
    seoDescription: "Faccette in ceramica e composito su misura al Centro Bastieri & Gaudiano di Matera.",
  }),
  T({
    slug: "ortodonzia-invisibile",
    order: 10,
    title: "Ortodonzia invisibile",
    category: "Ortodonzia",
    short: "Allineatori trasparenti di ultima generazione per correggere le malocclusioni in modo discreto.",
    intro:
      "L'ortodonzia invisibile utilizza una serie di mascherine trasparenti su misura (allineatori) che spostano gradualmente i denti. Sono rimovibili e poco visibili, ma richiedono costanza nell'utilizzo quotidiano indicato dal professionista.",
    indications: [
      "Affollamento o spaziature",
      "Alcuni tipi di morso alterato",
      "Recidive dopo precedenti trattamenti ortodontici",
    ],
    phases: [
      { title: "Visita e scansione 3D", text: "Valutazione ortodontica e scansione intraorale delle arcate." },
      { title: "Pianificazione digitale", text: "Simulazione dei movimenti dentali previsti, a scopo illustrativo." },
      { title: "Allineatori", text: "Consegna delle mascherine da cambiare secondo il programma stabilito." },
      { title: "Controlli e contenzione", text: "Controlli periodici e, a fine trattamento, contenzione per stabilizzare il risultato." },
    ],
    faqs: [
      { q: "Per quante ore al giorno vanno indossati?", a: "Il tempo di utilizzo viene indicato dal professionista; in genere è richiesto un uso quotidiano prolungato." },
      { q: "Sono adatti a tutti?", a: "Non tutti i casi sono trattabili con allineatori: lo si valuta con la visita ortodontica." },
    ],
    model: "aligner",
    relatedPosts: ["ortodonzia-invisibile"],
    seoTitle: "Ortodonzia invisibile con allineatori a Matera",
    seoDescription: "Allineatori trasparenti per adulti e ragazzi al Centro Bastieri & Gaudiano di Matera.",
  }),
  T({
    slug: "chirurgia-orale",
    order: 11,
    title: "Chirurgia orale e denti del giudizio",
    category: "Chirurgia",
    short: "Estrazioni semplici e complesse, compresi i denti del giudizio inclusi.",
    intro:
      "La chirurgia orale comprende le estrazioni e altri piccoli interventi. I denti del giudizio, se inclusi o mal posizionati, possono causare dolore, infezioni o problemi ai denti vicini e in questi casi può esserne indicata l'estrazione.",
    indications: [
      "Denti del giudizio inclusi o parzialmente erotti con episodi infiammatori",
      "Denti non recuperabili",
      "Necessità ortodontiche o protesiche",
    ],
    phases: [
      { title: "Valutazione radiografica", text: "Ortopantomografia o TAC per studiare la posizione del dente e i rapporti con le strutture vicine." },
      { title: "Intervento", text: "Estrazione in anestesia locale con tecniche il più possibile atraumatiche." },
      { title: "Indicazioni post-operatorie", text: "Istruzioni scritte su alimentazione, igiene e gestione dei giorni successivi." },
      { title: "Controllo", text: "Visita di controllo ed eventuale rimozione dei punti." },
    ],
    faqs: [
      { q: "Vanno sempre tolti i denti del giudizio?", a: "No. Se sono ben posizionati e sani possono restare; l'estrazione si valuta caso per caso." },
    ],
    model: "wisdom",
    relatedPosts: ["dente-del-giudizio"],
    seoTitle: "Estrazione denti del giudizio e chirurgia orale a Matera",
    seoDescription: "Chirurgia orale ed estrazione dei denti del giudizio al Centro Bastieri & Gaudiano di Matera.",
  }),
];

export const PATHOLOGIES: { key: ModelVariant; title: string; text: string }[] = [
  { key: "caries", title: "Carie", text: "Demineralizzazione di smalto e dentina causata dagli acidi prodotti dai batteri della placca. Se non trattata può raggiungere la polpa." },
  { key: "endo", title: "Pulpite", text: "Infiammazione della polpa dentale, spesso conseguenza di una carie profonda o di un trauma." },
  { key: "abscess", title: "Ascesso dentale", text: "Raccolta di pus dovuta a un'infezione, spesso all'apice della radice. Richiede una valutazione tempestiva." },
  { key: "gingivitis", title: "Gengivite", text: "Infiammazione delle gengive, con arrossamento e sanguinamento. In genere reversibile con igiene adeguata." },
  { key: "perio", title: "Parodontite", text: "Malattia dei tessuti di sostegno del dente con perdita di attacco e di osso. Va tenuta sotto controllo nel tempo." },
  { key: "wisdom", title: "Dente del giudizio incluso", text: "Terzo molare che non riesce a erompere correttamente e può causare infiammazioni ricorrenti." },
];
