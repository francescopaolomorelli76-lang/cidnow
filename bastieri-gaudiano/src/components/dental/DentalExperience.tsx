"use client";
import { Suspense, useCallback, useMemo, useState } from "react";
import { Canvas } from "@react-three/fiber";
import Link from "next/link";
import { ArchScene, defaultTarget, type ArchState, type Demo, type Pathology } from "./ArchScene";
import { layoutArch, toothFacts, toothName } from "./geometry";
import { useCapability } from "./capability";

const PATHOLOGIES: { key: Exclude<Pathology, null>; label: string; text: string }[] = [
  { key: "caries", label: "Carie", text: "Lesione dei tessuti duri del dente causata dagli acidi prodotti dai batteri della placca. Le zone scure indicano, in modo schematico, dove si forma più spesso: solchi e superfici tra i denti." },
  { key: "pulpitis", label: "Pulpite", text: "Infiammazione della polpa, il tessuto interno con nervi e vasi. Spesso è la conseguenza di una carie profonda: in sezione la polpa è evidenziata." },
  { key: "abscess", label: "Ascesso", text: "Raccolta di pus dovuta a un'infezione, spesso all'apice della radice. È una situazione che richiede una valutazione odontoiatrica tempestiva." },
  { key: "gingivitis", label: "Gengivite", text: "Infiammazione della gengiva, che appare arrossata e può sanguinare. In genere è reversibile con igiene professionale e domiciliare adeguate." },
  { key: "perio", label: "Parodontite", text: "Malattia dei tessuti di sostegno: la gengiva si ritira, si accumula tartaro e l'osso può riassorbirsi. Rappresentazione schematica della recessione nell'arcata inferiore." },
  { key: "wisdom", label: "Giudizio incluso", text: "Il terzo molare inferiore inclinato non riesce a erompere correttamente e resta parzialmente nell'osso." },
];

const DEMOS: { key: Exclude<Demo, null>; label: string; text: string; href: string }[] = [
  { key: "implant", label: "Impianto", text: "Simulazione illustrativa: il dente mancante viene sostituito da un impianto in titanio, poi dal moncone e dalla corona.", href: "/trattamenti/implantologia" },
  { key: "veneer", label: "Faccette", text: "Applicazione schematica di faccette sottili sulla superficie vestibolare dei denti anteriori.", href: "/trattamenti/faccette-estetiche" },
  { key: "aligner", label: "Allineatori", text: "Gli allineatori trasparenti accompagnano gradualmente i denti verso la posizione pianificata (movimento accelerato a scopo illustrativo).", href: "/trattamenti/ortodonzia-invisibile" },
  { key: "endo", label: "Devitalizzazione", text: "In sezione: la polpa infiammata viene rimossa e i canali vengono sagomati e sigillati con un materiale di otturazione.", href: "/trattamenti/endodonzia" },
  { key: "crown", label: "Corona", text: "Il dente viene preparato e ricoperto con una corona su misura.", href: "/trattamenti/corone-dentali" },
  { key: "whitening", label: "Sbiancamento", text: "Schiarimento progressivo del colore dello smalto. Il risultato reale varia da persona a persona.", href: "/trattamenti/sbiancamento-dentale" },
];

const initial: ArchState = {
  selected: null,
  hovered: null,
  section: false,
  xray: false,
  numbers: true,
  gap: 6,
  pathology: null,
  demo: null,
  demoKey: 0,
  resetKey: 0,
};

export default function DentalExperience({ fallbackImage = "/images/3d/arch.webp" }: { fallbackImage?: string }) {
  const cap = useCapability();
  const [force, setForce] = useState(false);
  const [state, setState] = useState<ArchState>(initial);
  const [tab, setTab] = useState<"esplora" | "patologie" | "trattamenti">("esplora");
  const teeth = useMemo(() => layoutArch(6), []);
  const set = useCallback((p: Partial<ArchState>) => setState((s) => ({ ...s, ...p })), []);
  const target = state.selected ?? defaultTarget(state.demo ?? state.pathology);
  const tooth = teeth.find((t) => t.fdi === target);
  const facts = tooth ? toothFacts(tooth.spec, tooth.fdi) : null;
  const pathology = PATHOLOGIES.find((p) => p.key === state.pathology);
  const demo = DEMOS.find((d) => d.key === state.demo);

  const show3D = cap === "full" || (cap === "low" && force);

  return (
    <div className="dx">
      <div className="dx-stage" aria-label="Arcata dentale tridimensionale interattiva">
        {show3D ? (
          <Canvas
            dpr={[1, 1.75]}
            camera={{ position: [0, 22, 92], fov: 36, near: 1, far: 600 }}
            gl={{ antialias: true, localClippingEnabled: true, preserveDrawingBuffer: false }}
            onCreated={({ gl }) => (gl.localClippingEnabled = true)}
          >
            <Suspense fallback={null}>
              <ArchScene state={state} onSelect={(fdi) => set({ selected: fdi })} onHover={(fdi) => set({ hovered: fdi })} />
            </Suspense>
          </Canvas>
        ) : (
          <div className="dx-fallback">
            {/* eslint-disable-next-line @next/next/no-img-element */}
            <img src={fallbackImage} alt="Rappresentazione tridimensionale dell'arcata dentale" />
            {cap !== "unknown" && (
              <div className="dx-fallback-msg glass">
                <p>
                  {cap === "none"
                    ? "Il tuo browser non supporta la grafica 3D: ecco una vista statica dell'arcata."
                    : "Per risparmiare batteria e dati mostriamo un'immagine statica."}
                </p>
                {cap === "low" && (
                  <button className="btn btn-primary btn-sm" onClick={() => setForce(true)}>
                    Avvia comunque l&apos;esperienza 3D
                  </button>
                )}
              </div>
            )}
          </div>
        )}
        {show3D && (
          <div className="dx-hint" aria-hidden>
            Trascina per ruotare · pizzica o usa la rotella per lo zoom · tocca un dente
          </div>
        )}
      </div>

      <aside className="dx-panel glass" aria-label="Controlli dell'esperienza 3D">
        <div className="dx-tabs" role="tablist">
          {(["esplora", "patologie", "trattamenti"] as const).map((t) => (
            <button key={t} role="tab" aria-selected={tab === t} className={tab === t ? "is-active" : ""} onClick={() => setTab(t)}>
              {t === "esplora" ? "Esplora" : t === "patologie" ? "Patologie" : "Trattamenti"}
            </button>
          ))}
        </div>

        {tab === "esplora" && (
          <div className="dx-section">
            <div className="dx-toggles">
              <Toggle label="Numerazione FDI" on={state.numbers} onChange={(v) => set({ numbers: v })} />
              <Toggle label="Struttura interna" on={state.section} onChange={(v) => set({ section: v, selected: state.selected ?? 11 })} />
              <Toggle label="Radici (gengiva trasparente)" on={state.xray} onChange={(v) => set({ xray: v })} />
            </div>
            <label className="dx-range">
              <span>Apertura arcate</span>
              <input type="range" min={1} max={20} value={state.gap} onChange={(e) => set({ gap: Number(e.target.value) })} />
            </label>
            {tooth && facts ? (
              <div className="dx-info">
                <p className="dx-num">Dente {tooth.fdi}</p>
                <h3>{toothName(tooth.fdi)}</h3>
                <p>{facts.role}</p>
                <ul>
                  <li>{facts.roots}</li>
                  <li>{facts.size}</li>
                  {facts.note && <li>{facts.note}</li>}
                </ul>
              </div>
            ) : (
              <p className="dx-muted">Seleziona un dente per vederne nome, numero secondo la notazione FDI e caratteristiche principali.</p>
            )}
          </div>
        )}

        {tab === "patologie" && (
          <div className="dx-section">
            <div className="dx-chips">
              {PATHOLOGIES.map((p) => (
                <button key={p.key} className={state.pathology === p.key ? "chip is-active" : "chip"} onClick={() => set({ pathology: state.pathology === p.key ? null : p.key, demo: null, selected: null, ...(p.key === "caries" ? { gap: Math.max(state.gap, 16) } : {}) })}>
                  {p.label}
                </button>
              ))}
            </div>
            {pathology ? <p className="dx-copy">{pathology.text}</p> : <p className="dx-muted">Scegli una condizione per visualizzarla sull&apos;arcata.</p>}
          </div>
        )}

        {tab === "trattamenti" && (
          <div className="dx-section">
            <div className="dx-chips">
              {DEMOS.map((d) => (
                <button key={d.key} className={state.demo === d.key ? "chip is-active" : "chip"} onClick={() => set({ demo: d.key, pathology: null, selected: null, demoKey: state.demoKey + 1, section: false })}>
                  {d.label}
                </button>
              ))}
            </div>
            {demo ? (
              <>
                <p className="dx-copy">{demo.text}</p>
                <div className="dx-actions">
                  <button className="btn btn-ghost btn-sm" onClick={() => set({ demoKey: state.demoKey + 1 })}>
                    Riproduci
                  </button>
                  <Link className="btn btn-primary btn-sm" href={demo.href}>
                    Scopri il trattamento
                  </Link>
                </div>
              </>
            ) : (
              <p className="dx-muted">Avvia un&apos;animazione dimostrativa.</p>
            )}
          </div>
        )}

        <div className="dx-footer">
          <button className="btn btn-ghost btn-sm" onClick={() => setState({ ...initial, resetKey: state.resetKey + 1 })}>
            Ripristina vista
          </button>
          <p className="dx-disclaimer">
            Rappresentazioni schematiche a scopo esclusivamente informativo: non costituiscono diagnosi né promessa di risultato. Per una valutazione è necessaria la visita.
          </p>
        </div>
      </aside>
    </div>
  );
}

function Toggle({ label, on, onChange }: { label: string; on: boolean; onChange: (v: boolean) => void }) {
  return (
    <button className={`toggle${on ? " is-on" : ""}`} role="switch" aria-checked={on} onClick={() => onChange(!on)}>
      <span className="toggle-track" aria-hidden>
        <span className="toggle-thumb" />
      </span>
      {label}
    </button>
  );
}
