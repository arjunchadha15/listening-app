# Decisions

Newest first. Each entry: the decision, why, and what would change it.

## 2026-12-14: Initial decisions

| Decision | Why | Revisit when |
| --- | --- | --- |
| Spotify data through Last.fm, not the Spotify Web API | New Spotify apps are capped at 5 users in development mode; full access requires 250k monthly users. Last.fm also gives exact play times and full history. | The app has enough users to apply for official Spotify access |
| No Spotify login cookies or unofficial endpoints | Breaks Spotify's terms, gives us full access to friends' accounts, can break overnight | Never |
| Apple Music from two sources (API + phone play counts) | The API keeps only 50 songs, has no timestamps, merges repeats, and reportedly stopped listing library songs in Aug 2026 | Phase 1 findings |
| Branching login: Last.fm for Spotify users, Sign in with Apple for Apple Music users | One real login per path; both create the same account | Before App Store launch (guideline 4.8: add Sign in with Apple to the Spotify path) |
| Supabase only, no FastAPI | At 15 users the background work is small; one service is simpler to learn and run; stats are SQL either way | Heavy analysis (taste matching, recommendations), history-file imports, or Edge Function time limits |
| XcodeGen for the iOS project | Claude Code can edit a readable `project.yml` instead of `.xcodeproj` files | Never needed to change so far |
| Friends see aggregates only, never listening times | Arjun's privacy choice for v1 | User feedback |
| Weeks run Monday to Sunday in the user's time zone | Matches Spotify's weekly stats | User feedback |
| No live now-playing, daily feed, reactions or SoundCloud in v1 | Keep v1 to the weekly ritual | After the friends test |
