/**
 * Contenuti predefiniti (seed) delle collezioni gestite dal pannello.
 * Nessun nome, titolo professionale, recensione o risultato è inventato:
 * dove i dati non erano disponibili nei materiali ricevuti ci sono campi da completare.
 */

export type TeamMember = {
  id: string;
  name: string;
  role: string;
  bio: string;
  photo: string;
  order: number;
  published: boolean;
};

export type Publication = {
  id: string;
  title: string;
  authors: string;
  source: string;
  year: string;
  url: string;
  abstract: string;
  published: boolean;
};

export type Faq = { id: string; q: string; a: string; category: string; order: number };

export type Technology = { id: string; title: string; text: string; icon: string; order: number };

export type OpeningDay = { day: string; open: boolean; slots: string };

export type Availability = {
  configured: boolean;
  slotMinutes: number;
  /** 0 = domenica … 6 = sabato → intervalli "09:00-13:00,15:00-19:00" */
  weekly: Record<string, string>;
  closures: string[]; // date YYYY-MM-DD
  minNoticeHours: number;
  maxDaysAhead: number;
};

export type Settings = {
  id: "settings";
  whatsapp: string;
  heroVideoUrl: string;
  heroPosterUrl: string;
  heroVideoMobileUrl: string;
  announcement: string;
  announcementActive: boolean;
  showCredit: boolean;
  facebook: string;
  instagram: string;
  tiktok: string;
  googleReviewsUrl: string;
  hoursNote: string;
  hours: OpeningDay[];
  availability: Availability;
};

export const DEFAULT_SETTINGS: Settings = {
  id: "settings",
  whatsapp: "393276139605", // numero WhatsApp pubblicato sul sito attuale
  heroVideoUrl: "/media/hero.mp4", // filmato originale dello studio (dal sito attuale)
  heroVideoMobileUrl: "/media/hero-mobile.mp4",
  heroPosterUrl: "/media/hero-poster.webp",
  announcement: "",
  announcementActive: false,
  showCredit: true, // previa approvazione del cliente
  facebook: "https://www.facebook.com/bastieriegaudiano.it/",
  instagram: "https://www.instagram.com/studio.bastieri.e.gaudiano/",
  tiktok: "https://www.tiktok.com/@studio_bastieri_gaudiano",
  googleReviewsUrl: "",
  hoursNote: "Orari da confermare con la segreteria.",
  hours: [
    { day: "Lunedì", open: true, slots: "" },
    { day: "Martedì", open: true, slots: "" },
    { day: "Mercoledì", open: true, slots: "" },
    { day: "Giovedì", open: true, slots: "" },
    { day: "Venerdì", open: true, slots: "" },
    { day: "Sabato", open: false, slots: "" },
    { day: "Domenica", open: false, slots: "" },
  ],
  availability: {
    // Finché la segreteria non configura le agende reali, il modulo raccoglie
    // una preferenza di data/fascia oraria e la richiesta viene confermata dallo studio.
    configured: false,
    slotMinutes: 30,
    weekly: { "1": "", "2": "", "3": "", "4": "", "5": "", "6": "", "0": "" },
    closures: [],
    minNoticeHours: 24,
    maxDaysAhead: 60,
  },
};

export const DEFAULT_TEAM: TeamMember[] = [
  {
    id: "andrea-bastieri",
    name: "Dott. Andrea Bastieri",
    role: "Direttore Sanitario",
    bio: "Iscritto all'Albo di Matera n° 222. Biografia professionale da completare a cura dello studio.",
    photo: "",
    order: 1,
    published: true,
  },
  {
    id: "profilo-2",
    name: "Profilo da completare",
    role: "Odontoiatra",
    bio: "Inserire nome, ruolo e percorso professionale verificati dal pannello amministrativo.",
    photo: "",
    order: 2,
    published: true,
  },
  {
    id: "profilo-3",
    name: "Profilo da completare",
    role: "Igienista dentale",
    bio: "Inserire nome, ruolo e percorso professionale verificati dal pannello amministrativo.",
    photo: "",
    order: 3,
    published: true,
  },
];

// Elenco ripreso dalla pagina «Pubblicazioni» del sito attuale: autori e anno da completare dal pannello.
export const DEFAULT_PUBLICATIONS: Publication[] = [
  { id: "agenesie-gummy-smile", title: "Agenesie e gummy smile: un caso clinico", authors: "", source: "Dental Journal", year: "", url: "https://www.dentaljournal.it/agenesie-gummy-smile-caso-clinico/", abstract: "", published: true },
  { id: "usura-dentale-estrema", title: "Usura dentale estrema: caso trattato con approccio multidisciplinare", authors: "", source: "Dental Journal", year: "", url: "https://www.dentaljournal.it/usura-dentale-estrema-caso-trattato-approccio-multidisciplinare/", abstract: "", published: true },
  { id: "recupero-spazio-protesico", title: "Recupero di spazio protesico in implantologia: strategie quotidiane", authors: "", source: "Dental Journal", year: "", url: "https://www.dentaljournal.it/recupero-spazio-protesico-implantologia-strategie-quotidiane/", abstract: "", published: true },
  { id: "open-barrier-membrane", title: "Open Barrier Membrane Technique con impianto post-estrattivo", authors: "", source: "Dental Journal", year: "", url: "https://www.dentaljournal.it/open-barrier-membrane-technique-impianto-post-estrattivo/", abstract: "", published: true },
  { id: "overdenture-locator", title: "Ancoraggio e stabilizzazione di protesi overdenture su impianti con sistema Locator", authors: "", source: "Dental Journal", year: "", url: "https://www.dentaljournal.it/ancoraggio-stabilizzazione-protesi-overdenture-impianti-locator/", abstract: "", published: true },
  { id: "replica-tragitto-mucoso", title: "Replica del tragitto mucoso: precisione ed estetica nella protesi implantare", authors: "", source: "Dental Journal", year: "", url: "https://www.dentaljournal.it/replica-tragitto-mucoso-tecnica-protesi-implantare/", abstract: "", published: true },
  { id: "espansione-ossea-dbe", title: "Espansione ossea controllata con Drill Bone Expanders", authors: "", source: "Sweden & Martina — casi clinici", year: "", url: "https://www.sweden-martina.com/it_it/cases/espansione_ossea_controllata_con_drill_bone_expanders_dbe_variabili_e_polifunzionalita-19733.html", abstract: "", published: true },
  { id: "split-crest-dbe", title: "Split crest mandibolare con ausilio di Drill Bone Expanders (D.B.E.)", authors: "", source: "", year: "", url: "", abstract: "", published: true },
  { id: "perimplantite", title: "Approccio chirurgico in un caso di perimplantite", authors: "", source: "Dental Journal", year: "", url: "https://www.dentaljournal.it/approccio-chirurgico-caso-perimplantite/", abstract: "", published: true },
];

export const DEFAULT_TECHNOLOGIES: Technology[] = [
  { id: "scanner", order: 1, icon: "scan", title: "Scanner intraorale", text: "Impronte digitali precise senza materiali da impronta tradizionali, utili per protesi, faccette e allineatori." },
  { id: "tac", order: 2, icon: "cube", title: "TAC 3D", text: "Diagnostica tridimensionale per pianificare con accuratezza implantologia e chirurgia orale." },
  { id: "digitale", order: 3, icon: "layers", title: "Flusso digitale", text: "Dalla scansione al progetto: pianificazione digitale dei trattamenti e comunicazione chiara con il paziente." },
  { id: "sterilizzazione", order: 4, icon: "shield", title: "Protocolli di sterilizzazione", text: "Ambienti sicuri e procedure rigorose di igiene e sterilizzazione dello strumentario." },
];

export const DEFAULT_FAQ: Faq[] = [
  { id: "f1", order: 1, category: "Prenotazioni", q: "Come posso prenotare una visita?", a: "Puoi inviare una richiesta dalla pagina Prenota, chiamare lo studio o scriverci su WhatsApp. La segreteria ti ricontatta per confermare giorno e orario." },
  { id: "f2", order: 2, category: "Prenotazioni", q: "La richiesta online è già un appuntamento confermato?", a: "No. La richiesta diventa un appuntamento solo dopo la conferma della segreteria, che ti arriva via email o telefono." },
  { id: "f3", order: 3, category: "Prenotazioni", q: "Posso spostare o annullare un appuntamento?", a: "Sì. Usa il link ricevuto nell'email di riepilogo oppure contatta lo studio." },
  { id: "f4", order: 4, category: "Lo studio", q: "Dove si trova lo studio?", a: "In Via Ugo La Malfa, 108 a Matera. Nella pagina Contatti trovi mappa e indicazioni stradali." },
  { id: "f5", order: 5, category: "Lo studio", q: "Quali tecnologie utilizzate?", a: "Tra le tecnologie indicate dallo studio ci sono lo scanner intraorale e la TAC 3D per diagnosi e pianificazione." },
  { id: "f6", order: 6, category: "Trattamenti", q: "Il sito può dirmi di quale trattamento ho bisogno?", a: "No. Le informazioni del sito sono generali: solo la visita con il professionista permette di valutare la tua situazione." },
  { id: "f7", order: 7, category: "Privacy", q: "Posso inviare radiografie o referti dal sito?", a: "Per tutelare i tuoi dati sanitari il sito non raccoglie documentazione clinica. Portala con te in occasione della visita." },
  { id: "f8", order: 8, category: "Urgenze", q: "Cosa faccio in caso di urgenza?", a: "Contatta lo studio telefonicamente. In caso di gonfiore esteso, difficoltà a respirare o deglutire, rivolgiti al pronto soccorso o chiama il 112." },
];

export type TourRoom = {
  id: string;
  title: string;
  text: string;
  panorama: string; // immagine equirettangolare 2:1 (foto 360° autentica)
  photo?: string; // foto autentica dell'ambiente, usata finché manca la panoramica 360°
  video?: string; // video facoltativo dell'ambiente
  hotspots: { to: string; yaw: number; pitch: number; label: string }[];
  order: number;
};

export const DEFAULT_TOUR: TourRoom[] = [
  { id: "reception", photo: "/images/studio/reception.webp", video: "/media/studio-tour.mp4", order: 1, title: "Reception", text: "Accoglienza e segreteria.", panorama: "", hotspots: [{ to: "attesa", yaw: 40, pitch: -4, label: "Sala d'attesa" }, { to: "studio-1", yaw: -70, pitch: -4, label: "Studi odontoiatrici" }] },
  { id: "attesa", photo: "/images/studio/waiting-1.webp", video: "/media/studio-tour.mp4", order: 2, title: "Sala d'attesa", text: "Uno spazio luminoso e accogliente.", panorama: "", hotspots: [{ to: "reception", yaw: -140, pitch: -4, label: "Reception" }] },
  { id: "studio-1", photo: "/images/studio/room-1.webp", video: "/media/studio-tour.mp4", order: 3, title: "Studi odontoiatrici", text: "Postazioni moderne per visite e trattamenti.", panorama: "", hotspots: [{ to: "sala-operativa", yaw: 60, pitch: -4, label: "Sala operativa" }, { to: "reception", yaw: 170, pitch: -4, label: "Reception" }] },
  { id: "sala-operativa", photo: "/images/studio/room-4.webp", video: "/media/studio-tour.mp4", order: 4, title: "Sala operativa", text: "Ambiente dedicato agli interventi chirurgici e implantari.", panorama: "", hotspots: [{ to: "diagnostica", yaw: 100, pitch: -4, label: "Diagnostica" }, { to: "studio-1", yaw: -120, pitch: -4, label: "Studi" }] },
  { id: "diagnostica", photo: "/images/studio/room-3.webp", video: "/media/studio-tour.mp4", order: 5, title: "Ambienti diagnostici", text: "Diagnostica per immagini e tecnologie digitali.", panorama: "", hotspots: [{ to: "sala-operativa", yaw: -80, pitch: -4, label: "Sala operativa" }] },
];
