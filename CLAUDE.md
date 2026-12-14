# CLAUDE.md

Instructions for Claude Code working in this repo. Read this file, then `docs/ARCHITECTURE.md`, before starting any task.

## The project

An iPhone app for a small friend group (10 to 15 people at first) to see each other's weekly and monthly listening across Spotify and Apple Music. V1 shows minutes, top 5 songs, artists and albums, and every song with its play count, per week and per month.

- Spotify data comes through **ListenBrainz** (ListenBrainz imports the user's Spotify plays; we read the ListenBrainz API). We do not use the Spotify Web API.
- **Everyone signs in with Apple.** Spotify users then connect a ListenBrainz username; Apple Music users grant MusicKit access.
- Apple Music data comes from the **Apple Music API** (recently played, polled by the server) plus **play counts read on the iPhone** (MediaPlayer framework).
- Backend is **Supabase only**: Postgres, Auth, Edge Functions (TypeScript/Deno), pg_cron. No separate server.
- iOS app is **SwiftUI**, project generated with **XcodeGen** from `ios/project.yml`. Never hand-edit `.xcodeproj` files; edit `project.yml` and regenerate.

## Who you're working with

Arjun is the founder. He's strong in SQL and data analysis and has shipped a SwiftUI app before, but backend work is newer to him. He wants to understand what's being built.

- Before writing code for a task, give a short plan in plain language: what files change and why.
- After finishing, summarize what changed, how to run or test it, and anything he must do by hand (Apple Developer portal, Supabase dashboard, Xcode signing).
- Explain backend concepts briefly when they first come up (an Edge Function, a migration, row-level security). One or two sentences, no lectures.
- Prefer the simplest thing that works for 15 users. Don't add infrastructure the plan doesn't call for.

## Hard rules

1. **No secrets in git.** API keys, the Apple `.p8` key, the Supabase service-role key and user tokens live in `.env` (local), Supabase secrets (Edge Functions) or the Xcode build config excluded from git. If you need a new secret, add a placeholder to `.env.example`.
2. **Exact play times never reach other users.** Friends only read weekly/monthly aggregates through the RPC functions in the stats layer. The `plays` table is readable only by its owner. Never add an endpoint, view or policy that exposes another user's `played_at`.
3. **Do not call the Spotify Web API or use Spotify login cookies.** Spotify data comes only from ListenBrainz.
4. **Do not create ListenBrainz or MusicBrainz accounts for users or automate their signup.** Users sign up on ListenBrainz's own pages.
5. **Database changes go through migrations** in `supabase/migrations/`. Never change the schema only in the dashboard.
6. **Stay inside the current phase.** Check `docs/DEVELOPMENT_PLAN.md`; if a task needs something from a later phase, say so instead of building it.
7. Respect ListenBrainz rate limits: read the `X-RateLimit-Remaining` / `X-RateLimit-Reset-In` headers and wait when remaining hits 0; back off on HTTP 429.

## Conventions

- **SQL:** snake_case; every table has `created_at timestamptz default now()`; timestamps are `timestamptz` in UTC; week math uses the user's `timezone` from `profiles`.
- **Edge Functions:** one folder per function in `supabase/functions/<name>/index.ts`; shared code in `supabase/functions/_shared/`. Validate input, return JSON errors with a status code.
- **Swift:** SwiftUI + `@Observable` models; async/await; one folder per feature under `ios/App/Features/`; services under `ios/App/Services/`. Use the `supabase-swift` package.
- **Commits:** small, one task each, message in the form `phase-N: what changed`.
- When a task from the plan is done, tick its box in `docs/DEVELOPMENT_PLAN.md` in the same commit.
- If you make a design decision the docs don't cover, add a short entry to `docs/DECISIONS.md`.

## Useful commands

```bash
supabase link --project-ref <ref>        # once, connects the CLI to the dev project
supabase db push                          # apply new migrations to the linked project
supabase functions deploy <name>          # deploy one Edge Function
supabase secrets set KEY=value            # set an Edge Function secret
cd ios && xcodegen generate               # regenerate the Xcode project after editing project.yml
```
