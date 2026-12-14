# Phase 1 prompts: prove the data on your own accounts

Goal: a week of your real listening in the database from both services, compared against Spotify's and Apple's own numbers. No real app screens yet.

Start each prompt in plan mode (Shift+Tab), read the plan, then let it run.

## 1.1 Initial migration

```
Phase 1, task 1.1. Create the first Supabase migration in supabase/migrations/ from the schema in
docs/ARCHITECTURE.md section 4. Also:
- enable row-level security on every table (policies come in Phase 2; for now only the service role writes)
- add a seed script scripts/seed-me.ts (Deno) that creates my auth user and profile using the
  service-role key from .env (my username and timezone come from .env: ME_USERNAME, ME_TIMEZONE)
Explain what a migration is in two sentences, show me the SQL, then run `supabase db push` and the seed.
Tick 1.1 in the plan and commit.
```

## 1.2 ListenBrainz pull

```
Phase 1, task 1.2. Write scripts/listenbrainz-pull.ts (Deno) that implements the sync algorithm in
docs/ARCHITECTURE.md section 2.1 for my user only:
- reads ME_LISTENBRAINZ_USERNAME (and LISTENBRAINZ_TOKEN if set) from .env
- first, check the ListenBrainz API docs and one real request to confirm how /1/user/{user}/listens
  sorts results with min_ts and max_ts, and page correctly; tell me what you found
- creates my 'listenbrainz' row in connections if missing, uses its sync_cursor with the 6-hour look-back
- on first run pulls the last 7 days; afterwards only newer listens
- writes plays with source 'listenbrainz', precision 'exact', raw_key = normalized "artist|title|album";
  keep duration_ms from additional_info when present
- for now creates a tracks row per new raw_key with title/artist/album/duration only (enrichment is
  task 1.6), and a track_aliases row
- respects the X-RateLimit headers and backs off on HTTP 429
- is safe to run twice (no duplicate plays)
Put ListenBrainz API code in supabase/functions/_shared/listenbrainz.ts so Phase 2 can reuse it.
Run it, then show me a count of plays per day for the last 7 days. Tick 1.2 and commit.
```

Also run it every 10 minutes during the test week (add a `--loop` flag), and have it log the gap between
each new listen's `listened_at` and the time we first saw it. That's how we measure ListenBrainz's lag.

## 1.3 Apple developer token

```
Phase 1, task 1.3. Write supabase/functions/_shared/appleToken.ts that creates an Apple Music
developer token (ES256 JWT, iss = APPLE_TEAM_ID, kid = APPLE_KEY_ID, exp = 180 days) from the .p8
file, plus scripts/apple-token.ts that prints a token for local testing. Test it by calling
GET https://api.music.apple.com/v1/catalog/us/songs/1440818588 and printing the song name.
Never print the private key. Tick 1.3 and commit.
```

## 1.4 iOS probe app

```
Phase 1, task 1.4. Create a minimal SwiftUI app in ios/ using XcodeGen (ios/project.yml). Bundle ID
and team come from an untracked ios/Config/Local.xcconfig (add a Local.example.xcconfig to git).
The app has one screen with three buttons and a log view:
1. "Connect Apple Music": MusicAuthorization.request(), then get the music user token with
   MusicUserTokenProvider using a developer token pasted into Local.xcconfig for now (Phase 2 replaces
   this with a server call). Show the first 8 characters only.
2. "Upload token": saves it to my 'apple_music' row in connections. For this phase only, write it
   with the anon key + a temporary RPC that checks a shared PROBE_SECRET; mark that RPC clearly as
   TEMPORARY and list it in DECISIONS.md as something to delete in Phase 2.
3. "Upload library counts": MPMediaQuery.songs(), and for each song with playbackStoreID and
   playCount > 0, upload {apple_song_id, play_count, last_played_at} into library_counts. Show how
   many songs were uploaded.
Add NSAppleMusicUsageDescription and the MusicKit capability. Tell me exactly what to click in Xcode
to run it on my iPhone. Tick 1.4 and commit.
```

## 1.5 Apple Music poller

```
Phase 1, task 1.5. Write scripts/apple-poll.ts (Deno) that implements the Source A snapshot diff
from docs/ARCHITECTURE.md section 2.2 for my user:
- reads my music user token from connections, developer token from _shared/appleToken.ts
- fetches recent/played/tracks in pages of 10 up to 50
- stores the snapshot in apple_snapshots, computes new plays with the diff algorithm, writes them
  with source 'apple_api', precision 'approx', played_at = now()
- the first run stores a snapshot and writes no plays
- --loop flag runs it every 10 minutes until stopped
Put the Apple API client in supabase/functions/_shared/appleMusic.ts and the diff as a pure function
in _shared/appleDiff.ts with unit tests (deno test) covering: no change, new songs, a replayed older
song, and no overlap. Run the tests, then start the loop and show me the first two results.
Tick 1.5 and commit.
```

Leave `apple-poll --loop` running on your Mac for the test week (keep the Mac awake, for example with `caffeinate -i`). Tap "Upload library counts" in the probe app once a day.

## 1.6 Song details

```
Phase 1, task 1.6. Write supabase/functions/_shared/enrich.ts implementing docs/ARCHITECTURE.md
section 2.3: for tracks missing duration_ms, look up Apple catalog songs by id, or search the catalog
for ListenBrainz tracks (match on normalized artist + title), fill duration, artwork, apple_song_id, isrc;
keep the ListenBrainz duration_ms when there's no match. If two tracks rows turn out to be the same Apple
song, merge them (repoint plays and aliases). Add scripts/enrich.ts to run it. Run it and report how
many tracks matched, fell back, or failed, with 10 examples of failures. Tick 1.6 and commit.
```

## 1.7 Comparison report

```
Phase 1, task 1.7. Write scripts/week-report.sql (or a Deno script) that, for a given week
(Monday to Sunday in my time zone), shows:
- total minutes and plays per source (listenbrainz, apple_api, apple_library)
- my top 10 songs, artists and albums for Spotify (ListenBrainz) and for Apple Music separately
- ListenBrainz lag: median and worst delay between listened_at and when we first saw the listen
- plays with no duration (unmatched songs)
- Apple: how many plays came from only the API, only library counts, or both
Run it for last week. I'll compare it with Spotify's weekly stats screen and Apple Music Replay and
give you the numbers.
```

## 1.8 Findings

```
Phase 1, task 1.8. Here are the numbers from Spotify and Apple for the same week: <paste>.
Compare them with the report, explain any gaps, and write a "Phase 1 findings" entry in
docs/DECISIONS.md: accuracy per source, ListenBrainz lag, what's missing and why, whether play counts
from my Mac reach the phone, whether to stay on ListenBrainz or switch to Last.fm Pro, and a go / change-plan recommendation for Phase 2. Tick 1.7 and 1.8 and commit.
```
