# Architecture

How the system works. If code and this document disagree, fix one of them in the same change.

## 1. System overview

```mermaid
flowchart LR
  subgraph Phone["iPhone app (SwiftUI)"]
    UI[Screens]
    LIB[Library count reader<br/>MediaPlayer]
    MK[MusicKit auth]
  end

  subgraph Supabase
    AUTH[Auth]
    DB[(Postgres)]
    EF[Edge Functions]
    CRON[pg_cron<br/>every 10 min]
  end

  LB[ListenBrainz API]
  AM[Apple Music API]
  SP[Spotify] -- ListenBrainz imports plays --> LB

  UI -- read stats via RPC --> DB
  UI -- Sign in with Apple --> AUTH
  LIB -- upload play-count changes --> EF
  MK -- music user token --> EF
  CRON --> EF
  EF -- listens --> LB
  EF -- recently played + catalog lookup --> AM
  EF --> DB
```

**Three jobs, all on Supabase:**

1. **Store:** Postgres holds users, connections, songs, plays, friendships.
2. **Serve the app:** the app reads its own data directly (row-level security) and friends' data only through RPC functions that return weekly/monthly aggregates.
3. **Background work:** Edge Functions, run every 10 minutes by pg_cron, pull new plays from ListenBrainz and Apple Music, look up song details, and hold the secrets.

## 2. Data sources

### 2.1 Spotify, through ListenBrainz

ListenBrainz is a free, open listening tracker run by the nonprofit MetaBrainz Foundation. We use it the way we'd have used Last.fm, without Last.fm's new paid API requirement.

- The user makes a free ListenBrainz account (it signs in with a MusicBrainz account) and connects Spotify in ListenBrainz settings, once. ListenBrainz then imports their Spotify plays on its own, whether our app is open or not.
- We read `GET https://api.listenbrainz.org/1/user/{username}/listens` with `min_ts` / `max_ts` (Unix seconds) and `count` (up to 100 per request). Each listen has `listened_at` (Unix seconds) and `track_metadata` (`artist_name`, `track_name`, `release_name`, and often `additional_info` with `duration_ms` and a Spotify ID).
- Listens are public, so reading them needs no user token. We store only the ListenBrainz username. An optional `LISTENBRAINZ_TOKEN` (our own account's token) can be sent to identify our app for rate limiting.
- Respect the `X-RateLimit-Remaining` and `X-RateLimit-Reset-In` response headers.
- **Known issue:** ListenBrainz's Spotify import can fall behind, sometimes by an hour or more, and occasionally stalls. Phase 1 measures how often.

**Sync algorithm (per ListenBrainz connection):**

```
cursor = connections.sync_cursor (latest listened_at saved), or (now - 7 days) on first sync
since = cursor - 6 hours          # look back: late imports can arrive with older timestamps
fetch every listen with listened_at > since (page with max_ts until none are left;
  verify the API's sort order in Phase 1 and page accordingly)
for each listen:
  upsert into plays (user_id, track_id, played_at=listened_at, precision='exact', source='listenbrainz')
  -- unique (user_id, source, played_at, raw_key) makes the look-back and re-runs safe
cursor = max(listened_at saved)
```

### 2.2 Apple Music, two sources

**Source A: Apple Music API, polled by the server.**

- Endpoint: `GET https://api.music.apple.com/v1/me/recent/played/tracks`
- Headers: `Authorization: Bearer <developer token>` and `Music-User-Token: <user token>`.
- Returns at most 50 songs, 10 per request (`limit=10&offset=0..40`), newest first.
- No timestamps. A replayed song moves to the top instead of appearing twice.
- Reported change (Aug 2026): songs saved in the user's library may no longer appear. Verify in Phase 1.

**Snapshot diff algorithm.** Each check stores the list of catalog song IDs (`apple_snapshots`). Because the list removes duplicates and moves replays to the front, the new plays are the shortest head of the new list such that the rest equals the old list with those head items removed:

```
prev = last snapshot (newest first), new = this snapshot
for j in 0..len(new):
  head = new[0:j]
  rest_expected = [x for x in prev if x not in head][0 : len(new) - j]
  if new[j:] == rest_expected:
    return head          # these are new plays (incl. replays of older songs)
return new               # no overlap: everything is new (we missed a window)
```

- Each new play gets `played_at = now`, `precision = 'approx'`.
- Known blind spot: a song that was already at the top and is replayed with nothing else in between looks like "no change." Source B covers it.
- First snapshot for a user: store it, create no plays (we don't know when those were played).

**Source B: play counts on the iPhone.**

- `MPMediaQuery.songs()` gives every library song with `playCount`, `lastPlayedDate` and `playbackStoreID` (the Apple Music catalog ID).
- Requires the Media Library permission (`NSAppleMusicUsageDescription`).
- The app stores the last counts it uploaded. On app open and on each `BGAppRefreshTask`, it sends only songs whose count went up: `{catalog_id, old_count, new_count, last_played_date}`.
- Counts only go up, so no plays are lost while the app is closed; they arrive late.
- Verify in Phase 1 whether counts from plays on other devices (Mac, iPad) sync to the phone through iCloud Music Library.

**Combining A and B (dedup).** For each user, song and sync window:

```
plays to record = max(plays seen by Source A, count increase from Source B)
```

The most recent of those plays uses `lastPlayedDate` from Source B when present (more accurate than "now"). Any extra plays are spread evenly between the previous library sync and `lastPlayedDate`, with `precision = 'approx'`.

### 2.3 Song details

- Apple songs arrive with a catalog ID: fetch `GET /v1/catalog/{storefront}/songs/{id}` once for length, artwork, album, artist, ISRC.
- ListenBrainz songs arrive as artist + title + album, often with `duration_ms`: search the Apple catalog (`/v1/catalog/{storefront}/search?types=songs&term=<artist title>&limit=5`) and pick the best match by normalized artist and title. If nothing matches, keep the ListenBrainz `duration_ms` and the track without an Apple ID.
- Every lookup is cached: `track_aliases` maps each raw source key to a `tracks` row, so each song is looked up once for everyone.
- Catalog calls need only the developer token, no user.

### 2.4 Minutes

`minutes = sum(tracks.duration_ms) / 60000` over counted plays. This overcounts partial plays and misses skipped ones. The app shows minutes as approximate. Phase 1 measures the gap against Spotify's weekly stats.

## 3. Accounts and login

**Everyone signs in with Apple** (one tap, Face ID). The first screen then asks **"What do you listen on?"** Spotify or Apple Music, and each answer leads to a different one-time connection step. There is one login for every user, and it satisfies App Store guideline 4.8 because no third-party login is used.

### 3.1 Sign in (everyone)

Sign in with Apple through `AuthenticationServices`, then `supabase.auth.signInWithIdToken(provider: .apple, idToken:, nonce:)`. Then profile setup (username, display name, optional photo).

### 3.2 Spotify: connect through ListenBrainz

```mermaid
sequenceDiagram
  participant App
  participant LB as ListenBrainz (in-app browser)
  participant EF as Edge Functions
  participant API as ListenBrainz API

  App->>LB: open listenbrainz.org in a sheet
  Note over App,LB: User signs up or signs in (free MusicBrainz account),<br/>then Settings → Music services → Spotify → Connect
  App->>App: user enters their ListenBrainz username
  App->>EF: listenbrainz-connect(username)
  EF->>API: GET /1/user/{username}/listen-count
  API-->>EF: 200 (user exists)
  EF-->>App: saved
  App->>App: "Play any song on Spotify"
  loop every 10 s, up to 3 min
    App->>EF: listenbrainz-check(since=start of check)
    EF->>API: GET /1/user/{username}/listens?min_ts=...
  end
  EF-->>App: first listen found (green check), or "still waiting"
```

- The sheet uses `ASWebAuthenticationSession` (not ephemeral) so a ListenBrainz sign-in in Safari carries over.
- Because ListenBrainz's Spotify import can lag, the check screen lets the user continue after 3 minutes. Settings then shows "Waiting for your first Spotify play" until the first listen arrives.
- **Known gap:** anyone could type someone else's username. Fine for a friends test; before a public launch, verify ownership with MusicBrainz OAuth.

### 3.3 Apple Music: connect with MusicKit

1. `MusicAuthorization.request()` (system pop-up).
2. Get the music user token with `MusicUserTokenProvider` (the developer token comes from the `apple-dev-token` function) and send it to the `apple-connect` function, which stores it encrypted.
3. Media Library permission (system pop-up), then the first library-count upload.

### 3.4 Adding a second source later

Settings offers "Connect Spotify" or "Connect Apple Music," which run the same steps for an existing user.

## 4. Database schema (draft)

Applied in `supabase/migrations/20261214225552_initial_schema.sql` (Phase 1, task 1.1). Change the schema with a new migration, then update this section. Row-level security is on for every table; policies arrive in Phase 2.

```sql
create table profiles (
  id uuid primary key references auth.users on delete cascade,
  username text unique not null,
  display_name text,
  avatar_url text,
  primary_source text check (primary_source in ('spotify','apple_music')),
  timezone text not null default 'America/New_York',
  created_at timestamptz default now()
);

create table connections (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references profiles on delete cascade,
  source text not null check (source in ('listenbrainz','apple_music','apple_library')),
  external_username text,          -- ListenBrainz username
  secret_ref text,                 -- Apple: id of the encrypted music user token in Supabase Vault
  sync_cursor text,                -- ListenBrainz: latest listened_at saved
  last_synced_at timestamptz,
  status text not null default 'active' check (status in ('active','waiting_first_play','needs_reauth','error')),
  last_error text,
  created_at timestamptz default now(),
  unique (user_id, source)
);

create table tracks (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  artist text not null,
  album text,
  duration_ms int,
  artwork_url text,
  apple_song_id text unique,
  isrc text,
  created_at timestamptz default now()
);

create table track_aliases (
  source text not null,            -- 'listenbrainz' | 'apple'
  raw_key text not null,           -- normalized "artist|title|album" or Apple catalog id
  track_id uuid not null references tracks,
  created_at timestamptz default now(),
  primary key (source, raw_key)
);
create index on track_aliases (track_id);

create table plays (
  id bigint generated always as identity primary key,
  user_id uuid not null references profiles on delete cascade,
  track_id uuid not null references tracks,
  played_at timestamptz not null,
  precision text not null check (precision in ('exact','approx')),
  source text not null check (source in ('listenbrainz','apple_api','apple_library')),
  raw_key text not null,
  created_at timestamptz default now(),
  unique (user_id, source, played_at, raw_key)
);
create index on plays (user_id, played_at);
create index on plays (track_id);

create table apple_snapshots (
  user_id uuid not null references profiles on delete cascade,
  taken_at timestamptz not null default now(),
  song_ids text[] not null,
  created_at timestamptz default now(),
  primary key (user_id, taken_at)
);

create table library_counts (
  user_id uuid not null references profiles on delete cascade,
  apple_song_id text not null,
  play_count int not null,
  last_played_at timestamptz,
  updated_at timestamptz default now(),
  created_at timestamptz default now(),
  primary key (user_id, apple_song_id)
);

create table friendships (
  requester uuid not null references profiles on delete cascade,
  addressee uuid not null references profiles on delete cascade,
  status text not null default 'pending' check (status in ('pending','accepted')),
  created_at timestamptz default now(),
  primary key (requester, addressee),
  check (requester <> addressee)
);
create index on friendships (addressee);
```

## 5. Stats layer and privacy

**Weeks** run Monday 00:00 to Sunday 23:59 in the user's time zone: `date_trunc('week', played_at at time zone p.timezone)`. Months are calendar months, same time zone.

**Views (owner-only, `security_invoker = true`):**

- `user_week_tracks`: user, week_start, track, plays, minutes
- `user_week_artists`: user, week_start, artist, plays, minutes
- `user_week_albums`: user, week_start, album, artist, plays, minutes
- `user_week_summary`: user, week_start, total minutes, total plays, unique songs, unique artists
- Month versions of each, or one set of views with a `period` column

**Friend access is RPC-only.** Functions declared `security definer` check that the caller is the user or an accepted friend, then return aggregates from the views. They never return `played_at`.

```
get_period_summary(target_user uuid, period text, period_start date)
get_period_top(target_user uuid, period text, period_start date, kind text, lim int)  -- kind: track|artist|album
get_period_all_tracks(target_user uuid, period text, period_start date)
get_feed(period_start date)            -- caller's accepted friends + self, one row per person
get_leaderboard(period_start date)     -- minutes this week and last week, per friend
```

**Row-level security:**

| Table | Owner can | Friends can | Everyone else |
| --- | --- | --- | --- |
| profiles | read, update | read (username, name, avatar) | read username only, for search |
| connections | read status only | nothing | nothing |
| plays, apple_snapshots, library_counts | read | nothing (RPC aggregates only) | nothing |
| friendships | read and change own rows | n/a | nothing |
| tracks, track_aliases | read | read | read |

Only Edge Functions (service role) write to `plays`, `tracks`, `connections` tokens and snapshots.

## 6. Edge Functions

| Function | Trigger | Does |
| --- | --- | --- |
| `listenbrainz-connect` | App | Checks the ListenBrainz username exists, saves the connection |
| `listenbrainz-check` | App (onboarding) | Returns whether a listen has arrived since a given time |
| `apple-dev-token` | App (signed-in users) | Returns a short-lived Apple developer token so the app can request the music user token |
| `apple-connect` | App | Stores the music user token encrypted |
| `library-upload` | App | Receives play-count increases, writes plays (dedup rule 2.2) |
| `sync-listenbrainz` | pg_cron, every 10 min | Runs 2.1 for every active ListenBrainz connection |
| `sync-apple` | pg_cron, every 10 min | Runs the snapshot diff for every active Apple connection |
| `enrich-tracks` | Called by the sync functions | Resolves raw songs to `tracks` (2.3) |

**Secrets (Supabase secrets, never in git):** `APPLE_TEAM_ID`, `APPLE_KEY_ID`, `APPLE_PRIVATE_KEY` (contents of the `.p8`), optional `LISTENBRAINZ_TOKEN`.

**Apple developer token:** an ES256 JWT signed with the `.p8` key (`iss` = team ID, `kid` = key ID, lasts up to 6 months). Generated in `_shared/appleToken.ts` and cached in memory.

**Failure handling:** if Apple returns an auth error, set `connections.status = 'needs_reauth'` and stop syncing that connection; the app shows a "Reconnect" banner. If a ListenBrainz username stops existing, same. If a ListenBrainz connection has had no new listens for 48 hours, flag it in the app ("Spotify plays haven't arrived in 2 days — check ListenBrainz").

## 7. iOS app

```
ios/
  project.yml                 XcodeGen spec
  App/
    App.swift
    Config/                   Supabase URL, anon key (from xcconfig, not committed)
    Services/
      SupabaseService.swift
      ListenBrainzService.swift    Guided setup sheet, username connect, first-play check
      AppleMusicService.swift      MusicKit authorization + user token
      LibrarySyncService.swift     Play-count diff + upload, BGAppRefreshTask
      StatsService.swift           RPC calls
    Features/
      Onboarding/                  Sign in with Apple, source picker, both connection paths, Spotify check screen
      Feed/                        Weekly cards + leaderboard
      PersonWeek/                  Summary, top 5 tabs, all songs
      Profile/
      Friends/
      Settings/                    Connections, reconnect
    Models/
```

**Capabilities:** Sign in with Apple, MusicKit (app ID service), Background Modes → Background fetch. **Info.plist:** `NSAppleMusicUsageDescription`, `BGTaskSchedulerPermittedIdentifiers`, URL scheme `listeningapp`.

## 8. Environments

- One Supabase project for development now. Add a separate production project before App Store launch.
- Test on a real iPhone: MusicKit and the media library don't work fully in the Simulator.
- Distribution: TestFlight external testing with a public link for friends (the first build gets a short beta review).
