-- Initial schema (Phase 1, task 1.1). Source of truth: docs/ARCHITECTURE.md section 4.
--
-- Row-level security is enabled on every table with NO policies yet, so the app's
-- anon/authenticated keys can read and write nothing. Only the service role (local
-- scripts now, Edge Functions in Phase 2) can touch these tables. Policies come in
-- Phase 2, task 2.5.

-- One row per user. Linked 1:1 to Supabase Auth's auth.users.
create table public.profiles (
  id uuid primary key references auth.users on delete cascade,
  username text unique not null,
  display_name text,
  avatar_url text,
  primary_source text check (primary_source in ('spotify', 'apple_music')),
  timezone text not null default 'America/New_York',
  created_at timestamptz not null default now()
);

-- A user's link to a data source (ListenBrainz username, Apple Music token, phone library).
create table public.connections (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles on delete cascade,
  source text not null check (source in ('listenbrainz', 'apple_music', 'apple_library')),
  external_username text,          -- ListenBrainz username
  secret_ref text,                 -- Apple: id of the encrypted music user token in Supabase Vault
  sync_cursor text,                -- ListenBrainz: latest listened_at saved
  last_synced_at timestamptz,
  status text not null default 'active'
    check (status in ('active', 'waiting_first_play', 'needs_reauth', 'error')),
  last_error text,
  created_at timestamptz not null default now(),
  unique (user_id, source)         -- also serves as the index on user_id
);

-- One row per distinct song, shared by everyone.
create table public.tracks (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  artist text not null,
  album text,
  duration_ms int,
  artwork_url text,
  apple_song_id text unique,
  isrc text,
  created_at timestamptz not null default now()
);

-- Maps each raw source key to a tracks row, so each song is looked up once.
create table public.track_aliases (
  source text not null,            -- 'listenbrainz' | 'apple'
  raw_key text not null,           -- normalized "artist|title|album" or Apple catalog id
  track_id uuid not null references public.tracks,
  created_at timestamptz not null default now(),
  primary key (source, raw_key)
);
create index track_aliases_track_id_idx on public.track_aliases (track_id);

-- Every play. Owner-only; friends only ever see aggregates (Phase 2 RPCs).
create table public.plays (
  id bigint generated always as identity primary key,
  user_id uuid not null references public.profiles on delete cascade,
  track_id uuid not null references public.tracks,
  played_at timestamptz not null,
  precision text not null check (precision in ('exact', 'approx')),
  source text not null check (source in ('listenbrainz', 'apple_api', 'apple_library')),
  raw_key text not null,
  created_at timestamptz not null default now(),
  unique (user_id, source, played_at, raw_key)   -- makes re-runs and look-backs safe
);
create index plays_user_id_played_at_idx on public.plays (user_id, played_at);
create index plays_track_id_idx on public.plays (track_id);

-- Apple Music "recently played" list at each poll, for the snapshot diff (ARCHITECTURE 2.2).
create table public.apple_snapshots (
  user_id uuid not null references public.profiles on delete cascade,
  taken_at timestamptz not null default now(),
  song_ids text[] not null,
  created_at timestamptz not null default now(),
  primary key (user_id, taken_at)
);

-- Last play counts uploaded from the user's iPhone library (ARCHITECTURE 2.2, Source B).
create table public.library_counts (
  user_id uuid not null references public.profiles on delete cascade,
  apple_song_id text not null,
  play_count int not null,
  last_played_at timestamptz,
  updated_at timestamptz not null default now(),
  created_at timestamptz not null default now(),
  primary key (user_id, apple_song_id)
);

create table public.friendships (
  requester uuid not null references public.profiles on delete cascade,
  addressee uuid not null references public.profiles on delete cascade,
  status text not null default 'pending' check (status in ('pending', 'accepted')),
  created_at timestamptz not null default now(),
  primary key (requester, addressee),
  check (requester <> addressee)
);
create index friendships_addressee_idx on public.friendships (addressee);

-- Lock everything down until Phase 2 adds policies.
alter table public.profiles        enable row level security;
alter table public.connections     enable row level security;
alter table public.tracks          enable row level security;
alter table public.track_aliases   enable row level security;
alter table public.plays           enable row level security;
alter table public.apple_snapshots enable row level security;
alter table public.library_counts  enable row level security;
alter table public.friendships     enable row level security;
