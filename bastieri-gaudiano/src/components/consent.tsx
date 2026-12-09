"use client";
import { createContext, useCallback, useContext, useEffect, useState } from "react";
import Link from "next/link";
import { usePathname } from "next/navigation";

/**
 * Gestione del consenso (GDPR / Linee guida Garante Privacy 2021 sui cookie).
 * Categorie: necessari (sempre attivi), funzionali (mappe e video incorporati di terze parti).
 * Il sito non usa cookie di profilazione né statistiche di terze parti.
 */
export type Consent = { necessary: true; functional: boolean; at: string; version: string };
const KEY = "bg-consent";
const VERSION = "2026-12";

type Ctx = { consent: Consent | null; save: (functional: boolean) => void; open: () => void };
const ConsentCtx = createContext<Ctx>({ consent: null, save: () => {}, open: () => {} });

export function useConsent() {
  return useContext(ConsentCtx);
}

export function ConsentProvider({ children }: { children: React.ReactNode }) {
  const [consent, setConsent] = useState<Consent | null>(null);
  const [show, setShow] = useState(false);
  const pathname = usePathname() || "";
  const technical = pathname.startsWith("/admin") || pathname.startsWith("/render-3d");

  useEffect(() => {
    try {
      const raw = localStorage.getItem(KEY);
      const c = raw ? (JSON.parse(raw) as Consent) : null;
      if (c && c.version === VERSION) setConsent(c);
      else setShow(true);
    } catch {
      setShow(true);
    }
    const open = () => setShow(true);
    window.addEventListener("open-cookie-settings", open);
    return () => window.removeEventListener("open-cookie-settings", open);
  }, []);

  const save = useCallback((functional: boolean) => {
    const c: Consent = { necessary: true, functional, at: new Date().toISOString(), version: VERSION };
    setConsent(c);
    setShow(false);
    try {
      localStorage.setItem(KEY, JSON.stringify(c));
    } catch {}
  }, []);

  return (
    <ConsentCtx.Provider value={{ consent, save, open: () => setShow(true) }}>
      {children}
      {show && !technical && <Banner onSave={save} current={consent} />}
    </ConsentCtx.Provider>
  );
}

function Banner({ onSave, current }: { onSave: (f: boolean) => void; current: Consent | null }) {
  const [custom, setCustom] = useState(false);
  const [functional, setFunctional] = useState(current?.functional ?? false);
  return (
    <div className="cookie glass" role="dialog" aria-modal="false" aria-labelledby="cookie-title">
      <h2 id="cookie-title">La tua privacy</h2>
      <p>
        Usiamo solo cookie tecnici necessari. Con il tuo consenso attiviamo anche contenuti di terze parti, come la mappa di Google, che possono impostare cookie propri.{" "}
        <Link href="/cookie-policy">Cookie Policy</Link>
      </p>
      {custom && (
        <div style={{ display: "grid", gap: 8 }}>
          <label className="check">
            <input type="checkbox" checked disabled /> Necessari — sempre attivi
          </label>
          <label className="check">
            <input type="checkbox" checked={functional} onChange={(e) => setFunctional(e.target.checked)} /> Funzionali — mappe e video incorporati
          </label>
        </div>
      )}
      <div className="cookie-actions">
        <button className="btn btn-ghost btn-sm" onClick={() => onSave(false)}>
          Rifiuta
        </button>
        {custom ? (
          <button className="btn btn-navy btn-sm" onClick={() => onSave(functional)}>
            Salva preferenze
          </button>
        ) : (
          <button className="btn btn-ghost btn-sm" onClick={() => setCustom(true)}>
            Personalizza
          </button>
        )}
        <button className="btn btn-primary btn-sm" onClick={() => onSave(true)}>
          Accetta tutti
        </button>
      </div>
    </div>
  );
}
