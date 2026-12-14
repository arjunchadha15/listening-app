# Decisions

Newest first. Each entry: the decision, why, and what would change it.

## 2026-12-14: Phase 1 seed account

| Decision | Why | Revisit when |
| --- | --- | --- |
| Phase 1 data hangs off a stand-in auth user (`aschadha@seed.invalid`) created by `scripts/seed-me.ts` | Sign in with Apple only exists once the app does (Phase 3); Phase 1 scripts still need a `profiles` row to attach plays to | Phase 3: after Arjun's first Sign in with Apple, move his `profiles`, `connections` and `plays` rows to the new user id (or delete the seed data and re-sync) |
| Every table gets `created_at`, including `track_aliases`, `apple_snapshots`, `library_counts` (not in the first draft) | Repo convention | Never |

## 2026-12-14: Initial decisions

| Decision | Why | Revisit when |
| --- | --- | --- |
| Spotify data through ListenBrainz, not the Spotify Web API | Spotify's development mode allows 5 users and one app per developer; full access requires 250k monthly users. ListenBrainz is free, has no user cap, and gives exact play times. | ListenBrainz's Spotify import proves unreliable in Phase 1 (then Last.fm Pro), or the app has enough users to apply for official Spotify access |
| Not Last.fm (for now) | Since 2026-12-01, Last.fm API keys only work if the key owner pays for Last.fm Pro. It's the fallback if ListenBrainz lags too much: about $5/month, only the app owner pays, the architecture barely changes. | Phase 1 findings |
| No Spotify login cookies or unofficial endpoints | Breaks Spotify's terms, gives us full access to friends' accounts, can break overnight | Never |
| Apple Music from two sources (API + phone play counts) | The API keeps only 50 songs, has no timestamps, merges repeats, and reportedly stopped listing library songs in Aug 2026 | Phase 1 findings |
| Sign in with Apple for everyone; Spotify users then connect a ListenBrainz username | One login for all users; no third-party login, so App Store guideline 4.8 is satisfied; ListenBrainz listens are public, so no second login into our app is needed | Before public launch: verify username ownership with MusicBrainz OAuth |
| Supabase only, no FastAPI | At 15 users the background work is small; one service is simpler to learn and run; stats are SQL either way | Heavy analysis (taste matching, recommendations), history-file imports, or Edge Function time limits |
| XcodeGen for the iOS project | Claude Code can edit a readable `project.yml` instead of `.xcodeproj` files | Never needed to change so far |
| Friends see aggregates only, never listening times | Arjun's privacy choice for v1 | User feedback |
| Weeks run Monday to Sunday in the user's time zone | Matches Spotify's weekly stats | User feedback |
| No live now-playing, daily feed, reactions or SoundCloud in v1 | Keep v1 to the weekly ritual | After the friends test |
