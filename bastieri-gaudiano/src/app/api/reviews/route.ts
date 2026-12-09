import { json } from "@/lib/api";

export const revalidate = 21600; // 6 ore

/**
 * Recensioni Google autentiche tramite Google Places API (New), strumento ufficiale.
 * Richiede GOOGLE_PLACES_API_KEY e GOOGLE_PLACE_ID (servizio Google soggetto ai suoi termini
 * e a eventuali costi: attivarlo solo con autorizzazione dello studio).
 * Senza configurazione restituisce `configured: false` e il sito mostra solo il collegamento alla scheda Google.
 */
export async function GET() {
  const key = process.env.GOOGLE_PLACES_API_KEY;
  const place = process.env.GOOGLE_PLACE_ID;
  if (!key || !place) return json({ configured: false, reviews: [] });
  try {
    const res = await fetch(`https://places.googleapis.com/v1/places/${encodeURIComponent(place)}?languageCode=it`, {
      headers: { "X-Goog-Api-Key": key, "X-Goog-FieldMask": "rating,userRatingCount,reviews,googleMapsUri" },
      next: { revalidate: 21600 },
    });
    if (!res.ok) return json({ configured: true, error: true, reviews: [] });
    const data = await res.json();
    type R = { rating: number; text?: { text: string }; originalText?: { text: string }; relativePublishTimeDescription?: string; authorAttribution?: { displayName?: string; photoUri?: string; uri?: string }; googleMapsUri?: string };
    return json({
      configured: true,
      rating: data.rating ?? null,
      total: data.userRatingCount ?? null,
      url: data.googleMapsUri ?? null,
      reviews: ((data.reviews as R[]) || []).map((r) => ({
        rating: r.rating,
        text: r.text?.text || r.originalText?.text || "",
        when: r.relativePublishTimeDescription || "",
        author: r.authorAttribution?.displayName || "Utente Google",
        authorUrl: r.authorAttribution?.uri || "",
        photo: r.authorAttribution?.photoUri || "",
      })),
    });
  } catch {
    return json({ configured: true, error: true, reviews: [] });
  }
}
