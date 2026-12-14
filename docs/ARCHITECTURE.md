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

  LFM[Last.fm API]
  AM[Apple Music API]
  SP[Spotify] -- scrobbles every play --> LFM

  UI -- read stats via RPC --> DB
  UI -- sign in --> AUTH
  LIB -- upload play-count changes --> EF
  MK -- music user token --> EF
  CRON --> EF
  EF -- recent tracks --> LFM
  EF -- recently played + catalog lookup --> AM
  EF --> DB
```

**Three jobs, all on Supabase:**

1. **Store:** Postgres holds users, connections, songs, plays, friendships.
2. **Serve the app:** the app reads its own data directly (row-level security) and friends' data only through RPC functions that return weekly/monthly aggregates.
3. **Background work:** Edge Functions, run every 10 minutes by pg_cron, pull new plays from Last.fm and Apple Music, look up song details, and hold the secrets.

## 2. Data sources

### 2.1 Spotify, through Last.fm

- The user links Spotify to Last.fm once, on Last.fm's website. Spotify then scrobbles every play, from any device, whether our app is open or not.
- We read `user.getRecentTracks` (up to 200 per page, paginated, each play with a Unix timestamp `uts`).
- A track currently playing comes back with `nowplaying="true"` and no timestamp. Ignore it for stats; use it only for the onboarding "play a song" check.
- Last.fm scrobbles a track once it has played for half its length or 4 minutes, whichever comes first. Skips don't count.
- `user.getRecentTracks` can be read with just the API key if the user's listening is public. We still store the user's session key from web auth so it works if they hide their history.

**Sync algorithm (per Last.fm connection):**

```
cursor = connections.sync_cursor (last saved uts), or (now - 7 days) on first sync
page = 1
loop:
  GET user.getRecentTracks(user, from=cursor+1, limit=200, page)
  for each track with a timestamp:
    upsert into plays (user_id, track_id, played_at=uts, precision='exact', source='lastfm')
    -- unique (user_id, source, played_at, raw_key) makes re-runs safe
  stop when page >= totalPages
cursor = max(uts saved)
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
- Last.fm songs arrive as artist + title + album: search the Apple catalog (`/v1/catalog/{storefront}/search?types=songs&term=<artist title>&limit=5`), pick the best match by normalized artist and title. If nothing matches, fall back to Last.fm `track.getInfo` for duration and keep the track without an Apple ID.
- Every lookup is cached: `track_aliases` maps each raw source key to a `tracks` row, so each song is looked up once for everyone.
- Catalog calls need only the developer token, no user.

### 2.4 Minutes

`minutes = sum(tracks.duration_ms) / 60000` over counted plays. This overcounts partial plays and misses skipped ones. The app shows minutes as approximate. Phase 1 measures the gap against Spotify's weekly stats.

## 3. Accounts and login

The first screen asks **"What do you listen on?"** Spotify or Apple Music. Each path has one real login. Both create the same `profiles` row.

### 3.1 Spotify path: sign in with Last.fm

```mermaid
sequenceDiagram
  participant App
  participant EF as Edge Function
  participant LFM as Last.fm
  participant SB as Supabase Auth

  App->>EF: lastfm-start (mode=login)
  EF->>EF: create oauth_states row (state id, mode, expires in 10 min)
  EF-->>App: Last.fm auth URL (cb = lastfm-callback?state=...)
  App->>LFM: open URL in ASWebAuthenticationSession
  Note over App,LFM: User signs in or signs up on Last.fm, approves app
  LFM->>EF: redirect to lastfm-callback?state=...&token=...
  EF->>LFM: auth.getSession(token) signed with shared secret
  LFM-->>EF: session key + username
  EF->>SB: find or create user for this Last.fm username (admin API)
  EF->>SB: generate one-time magic-link token for that user
  EF-->>App: redirect listeningapp://auth?token_hash=...
  App->>SB: verifyOtp(token_hash, type: email)
  SB-->>App: logged-in session
```

- Supabase has no built-in Last.fm login, so `lastfm-callback` creates the user itself. The account's email is synthetic (for example `lastfm-<username>@users.<our-domain>`) and is never emailed.
- The redirect to the app carries a one-time, short-lived token, not a session.
- Verify in Phase 2 that Last.fm keeps our `state` query parameter when it appends `token` to the callback URL. If it doesn't, put the state in the callback path instead.
- After login: the **Connect Spotify** screen opens Last.fm's Spotify connect page in the same sheet. Then the **check screen** asks the user to play any song on Spotify and polls `user.getRecentTracks` for a `nowplaying` track until it appears.
- **App Store rule 4.8:** before public App Store submission, the Spotify path must also offer Sign in with Apple (then connect Last.fm as in 3.3).

### 3.2 Apple Music path: Sign in with Apple

1. Sign in with Apple through `AuthenticationServices`, then `supabase.auth.signInWithIdToken(provider: .apple, idToken:, nonce:)`.
2. `MusicAuthorization.request()` (system pop-up).
3. Get the music user token with `MusicUserTokenProvider` and send it to the `apple-connect` function, which stores it encrypted.
4. Media Library permission (system pop-up), then the first library-count upload.

### 3.3 Adding a second source later

Settings offers "Connect Last.fm" or "Connect Apple Music." Same flows, but `lastfm-start` is called with `mode=connect` and the user's session, so the callback attaches the connection to the existing user instead of creating one.

## 4. Database schema (draft)

The Phase 1 migration starts from this. Change it there, then update this section.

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
  source text not null check (source in ('lastfm','apple_music','apple_library')),
  external_username text,          -- Last.fm username
  secret_ref text,                 -- id of the encrypted token in Supabase Vault
  sync_cursor text,                -- Last.fm: last uts saved
  last_synced_at timestamptz,
  status text not null default 'active' check (status in ('active','needs_reauth','error')),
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
  source text not null,            -- 'lastfm' | 'apple'
  raw_key text not null,           -- normalized "artist|title|album" or Apple catalog id
  track_id uuid not null references tracks,
  primary key (source, raw_key)
);

create table plays (
  id bigint generated always as identity primary key,
  user_id uuid not null references profiles on delete cascade,
  track_id uuid not null references tracks,
  played_at timestamptz not null,
  precision text not null check (precision in ('exact','approx')),
  source text not null check (source in ('lastfm','apple_api','apple_library')),
  raw_key text not null,
  created_at timestamptz default now(),
  unique (user_id, source, played_at, raw_key)
);
create index on plays (user_id, played_at);

create table apple_snapshots (
  user_id uuid not null references profiles on delete cascade,
  taken_at timestamptz not null default now(),
  song_ids text[] not null,
  primary key (user_id, taken_at)
);

create table library_counts (
  user_id uuid not null references profiles on delete cascade,
  apple_song_id text not null,
  play_count int not null,
  last_played_at timestamptz,
  updated_at timestamptz default now(),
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

create table oauth_states (
  id uuid primary key default gen_random_uuid(),
  mode text not null check (mode in ('login','connect')),
  user_id uuid references profiles,   -- set when mode = 'connect'
  expires_at timestamptz not null,
  used_at timestamptz
);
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
| `lastfm-start` | App | Creates an `oauth_states` row, returns the Last.fm auth URL |
| `lastfm-callback` | Last.fm redirect | Exchanges the token for a session, creates or attaches the account, redirects to the app |
| `lastfm-check` | App (onboarding) | Returns the user's now-playing track, if any |
| `apple-dev-token` | App (signed-in users) | Returns a short-lived Apple developer token so the app can request the music user token |
| `apple-connect` | App | Stores the music user token encrypted |
| `library-upload` | App | Receives play-count increases, writes plays (dedup rule 2.2) |
| `sync-lastfm` | pg_cron, every 10 min | Runs 2.1 for every active Last.fm connection |
| `sync-apple` | pg_cron, every 10 min | Runs the snapshot diff for every active Apple connection |
| `enrich-tracks` | Called by the sync functions | Resolves raw songs to `tracks` (2.3) |

**Secrets (Supabase secrets, never in git):** `LASTFM_API_KEY`, `LASTFM_SHARED_SECRET`, `APPLE_TEAM_ID`, `APPLE_KEY_ID`, `APPLE_PRIVATE_KEY` (contents of the `.p8`), `APP_REDIRECT_SCHEME`.

**Apple developer token:** an ES256 JWT signed with the `.p8` key (`iss` = team ID, `kid` = key ID, lasts up to 6 months). Generated in `_shared/appleToken.ts` and cached in memory.

**Failure handling:** if a source returns an auth error, set `connections.status = 'needs_reauth'` and stop syncing that connection. The app shows a "Reconnect" banner.

## 7. iOS app

```
ios/
  project.yml                 XcodeGen spec
  App/
    App.swift
    Config/                   Supabase URL, anon key (from xcconfig, not committed)
    Services/
      SupabaseService.swift
      LastFMAuthService.swift      ASWebAuthenticationSession flow
      AppleMusicService.swift      MusicKit authorization + user token
      LibrarySyncService.swift     Play-count diff + upload, BGAppRefreshTask
      StatsService.swift           RPC calls
    Features/
      Onboarding/                  Source picker, both login paths, Spotify check screen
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
