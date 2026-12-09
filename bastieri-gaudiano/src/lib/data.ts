import "server-only";
import { list, get } from "./store";
import { DEFAULT_SETTINGS, type Faq, type Publication, type Settings, type TeamMember, type Technology, type TourRoom } from "./content";
import type { Treatment } from "./treatments";
import type { Post } from "./posts";

export async function getSettings(): Promise<Settings> {
  const s = await get<Settings>("settings", "settings");
  return {
    ...DEFAULT_SETTINGS,
    ...(s || {}),
    availability: { ...DEFAULT_SETTINGS.availability, ...(s?.availability || {}) },
    hours: s?.hours?.length ? s.hours : DEFAULT_SETTINGS.hours,
  };
}

export async function getTreatments() {
  return (await list<Treatment>("treatments")).sort((a, b) => (a.order ?? 99) - (b.order ?? 99));
}
export async function getTreatment(slug: string) {
  return (await getTreatments()).find((t) => t.slug === slug) ?? null;
}
export async function getPosts() {
  return (await list<Post>("posts"))
    .filter((p) => p.published)
    .sort((a, b) => (b.publishedAt || "").localeCompare(a.publishedAt || ""));
}
export async function getPost(slug: string) {
  return (await getPosts()).find((p) => p.slug === slug) ?? null;
}
export async function getTeam() {
  return (await list<TeamMember>("team")).filter((m) => m.published).sort((a, b) => a.order - b.order);
}
export async function getPublications() {
  return (await list<Publication>("publications"))
    .filter((p) => p.published)
    .sort((a, b) => (b.year || "").localeCompare(a.year || ""));
}
export async function getFaq() {
  return (await list<Faq>("faq")).sort((a, b) => a.order - b.order);
}
export async function getTechnologies() {
  return (await list<Technology>("technologies")).sort((a, b) => a.order - b.order);
}
export async function getTour() {
  return (await list<TourRoom>("tour")).sort((a, b) => a.order - b.order);
}
