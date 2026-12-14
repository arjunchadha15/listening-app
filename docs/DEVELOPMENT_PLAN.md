# Development plan

Five phases to a TestFlight test with 10 to 15 friends, roughly 5 to 7 weeks. Each phase ends with a "done when" check. **Phase 1 is a gate:** no app screens get built until your own Spotify and Apple Music data checks out.

Prompts for each task are in [`docs/prompts/`](prompts/). Tick boxes here as tasks finish.

---

## Phase 0: Setup (1 to 2 days)

Mostly manual. Steps are in [SETUP_ACCOUNTS.md](SETUP_ACCOUNTS.md); the prompt file is [prompts/phase-0.md](prompts/phase-0.md).

- [x] Install tools: Xcode, VS Code + Claude Code extension, Homebrew, Supabase CLI, XcodeGen, Deno
- [x] Apple Developer: app ID `com.arjunchadha.listeningapp` with Sign in with Apple and MusicKit enabled
- [x] Apple Developer: Media ID and MusicKit key (Key ID `KKK2LLP38M`, Team ID `3DZUV94U4D`); `.p8` stored in `~/keys/`
- [ ] ListenBrainz: your account created and Spotify connected; a few test plays show up on your profile
- [x] Supabase: dev project created; URL, anon key, service-role key saved
- [x] Repo cloned locally, `.env` filled in from `.env.example`, `supabase link` done

**Done when:** `supabase projects list` shows the dev project, and your ListenBrainz profile shows songs you played on Spotify.

---

## Phase 1: Prove the data on your own accounts (3 to 5 days, then 1 week of collecting)

Prompts: [prompts/phase-1.md](prompts/phase-1.md)

- [ ] 1.1 Initial migration: schema from ARCHITECTURE section 4, pushed to the dev project
- [ ] 1.2 `scripts/listenbrainz-pull`: pulls your ListenBrainz plays into `plays` (exact times)
- [ ] 1.3 `scripts/apple-token`: generates the Apple developer token from the `.p8`
- [ ] 1.4 Minimal iOS "probe" app: MusicKit permission, gets your music user token, reads library play counts, uploads both
- [ ] 1.5 `scripts/apple-poll`: snapshot diff every 10 minutes, run on your Mac for the test week
- [ ] 1.6 Song details lookup: Apple catalog for durations and artwork
- [ ] 1.7 Comparison queries: your week by source vs. Spotify's weekly stats and Apple Music Replay
- [ ] 1.8 Write up findings in `docs/DECISIONS.md` (accuracy, gaps, the iCloud play-count question)

**Done when (the gate):**

- Songs you remember playing on both services are present for the week.
- Spotify minutes from ListenBrainz are within about 15% of Spotify's own weekly number.
- ListenBrainz's Spotify import never fell more than a few hours behind. If it stalls often, switch the Spotify source to Last.fm Pro (about $5/month, only you pay; see DECISIONS.md).
- Apple Music plays from both sources together look complete for a week of normal listening.

If Apple misses too much, stop and rethink the Apple path before Phase 2.

---

## Phase 2: Backend pipeline (about 1 week)

Prompts: [prompts/phase-2.md](prompts/phase-2.md)

- [ ] 2.1 Shared code: ListenBrainz client, Apple token + client, track enrichment (`supabase/functions/_shared/`)
- [ ] 2.2 `sync-listenbrainz` and `sync-apple` Edge Functions, scheduled every 10 minutes with pg_cron
- [ ] 2.3 `library-upload` Edge Function with the A+B dedup rule
- [ ] 2.4 Stats views and RPC functions (ARCHITECTURE section 5)
- [ ] 2.5 Row-level security policies and a test that a friend can't read `played_at`
- [ ] 2.6 Connection functions: `listenbrainz-connect`, `listenbrainz-check`, `apple-dev-token`, `apple-connect`
- [ ] 2.7 Apple tokens stored in Supabase Vault; `needs_reauth` and "no listens in 48 hours" handling

**Done when:** your plays keep arriving for 48 hours with no scripts running on your Mac, and `get_period_top` returns your top 5 for this week.

---

## Phase 3: iOS app (2 to 3 weeks)

Prompts: [prompts/phase-3.md](prompts/phase-3.md)

- [ ] 3.1 App shell: XcodeGen project, Supabase client, config, navigation
- [ ] 3.2 Onboarding: Sign in with Apple, profile, source picker, Apple Music path (MusicKit, media library, first upload)
- [ ] 3.3 Onboarding, Spotify path: guided ListenBrainz sheet, username connect, "play a song" check
- [ ] 3.4 Library sync service: diff + upload on open and in background refresh
- [ ] 3.5 Person's week screen: summary, top 5 tabs (songs, artists, albums), all songs
- [ ] 3.6 Week/month toggle and swiping back through past periods
- [ ] 3.7 Feed: weekly cards and minutes leaderboard
- [ ] 3.8 Friends: search by username, invite link, accept requests
- [ ] 3.9 Profile and Settings: connection status, reconnect, add a second source
- [ ] 3.10 Empty, loading and error states

**Done when:** you and one friend (one Spotify, one Apple Music) can onboard from scratch on real phones, add each other, and see each other's week.

---

## Phase 4: TestFlight with 10 to 15 friends (2+ weeks)

Prompts: [prompts/phase-4.md](prompts/phase-4.md)

- [ ] 4.1 App Store Connect record, app icon, privacy details, TestFlight test information
- [ ] 4.2 Basic analytics events: onboarding step reached, onboarding finished, app opened, screen viewed
- [ ] 4.3 External TestFlight group with a public link; first build through beta review
- [ ] 4.4 Invite friends; watch onboarding completion for the first 3 days
- [ ] 4.5 After week 1, ask each friend if their minutes and top songs match Spotify or Apple
- [ ] 4.6 Fix list from feedback, second build

**Track:** share who finish onboarding (Spotify path vs Apple path), sync errors per day, weekly opens, Monday opens.

---

## After the friends test (not scheduled)

- Check MetaBrainz's commercial-use terms before any public launch or revenue
- Verify ListenBrainz username ownership with MusicBrainz OAuth
- Separate production Supabase project
- Apply for official Spotify Web API access once there's traction
- Import full listening history files from Spotify and Apple
- Reactions and comments, SoundCloud, live now-playing
