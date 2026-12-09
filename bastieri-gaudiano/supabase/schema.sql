-- Bastieri & Gaudiano — struttura database (Supabase / PostgreSQL)
-- Eseguire una volta nell'editor SQL del progetto Supabase.

create table if not exists public.documents (
  collection text not null,
  id text not null,
  data jsonb not null,
  updated_at timestamptz not null default now(),
  primary key (collection, id)
);

create index if not exists documents_collection_idx on public.documents (collection);
create index if not exists documents_updated_idx on public.documents (updated_at desc);

-- Row Level Security attiva e NESSUNA policy pubblica:
-- solo il server (service role key, mai esposta al browser) può leggere e scrivere.
alter table public.documents enable row level security;
revoke all on public.documents from anon, authenticated;

-- Collezioni usate:
--   settings, treatments, technologies, team, posts, publications, faq, tour, media  (contenuti)
--   bookings (richieste di appuntamento, contengono dati personali)
--   messages (modulo contatti), users (personale), audit (registro operazioni)

-- Bucket per foto, video e modelli 3D caricati dal pannello (lettura pubblica, scrittura solo server).
insert into storage.buckets (id, name, public)
values ('media', 'media', true)
on conflict (id) do nothing;
