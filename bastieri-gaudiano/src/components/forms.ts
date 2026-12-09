"use client";
/** Utilità per i moduli: invio JSON con gestione errori e modalità anteprima statica. */
export const STATIC_PREVIEW = process.env.NEXT_PUBLIC_STATIC_PREVIEW === "1";

export async function postJson<T = unknown>(url: string, body: unknown, method = "POST"): Promise<{ ok: true; data: T } | { ok: false; error: string }> {
  if (STATIC_PREVIEW) return { ok: false, error: "Anteprima statica: l'invio è disattivato. Nel sito pubblicato la richiesta viene registrata e notificata alla segreteria." };
  try {
    const res = await fetch(url, { method, headers: { "Content-Type": "application/json" }, body: JSON.stringify(body) });
    const data = await res.json().catch(() => ({}));
    if (!res.ok) return { ok: false, error: (data as { error?: string }).error || "Si è verificato un errore. Riprova o chiama lo studio." };
    return { ok: true, data: data as T };
  } catch {
    return { ok: false, error: "Connessione non disponibile. Riprova o chiama lo studio." };
  }
}
