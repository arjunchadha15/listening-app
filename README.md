# Listening App (working name)

An iPhone app where a small group of friends see each other's weekly and monthly listening across Spotify and Apple Music: minutes, top 5 songs, artists and albums, and every song with its play count.

**Status:** Phase 1 (prove the data). See [docs/DEVELOPMENT_PLAN.md](docs/DEVELOPMENT_PLAN.md).

## How the data gets in

| Service | Route | Quality |
| --- | --- | --- |
| Spotify | Spotify → ListenBrainz (user links them once) → our server reads ListenBrainz | Exact plays with exact times; import can lag |
| Apple Music | Apple Music API (server, every 10 min) + play counts read on the iPhone | Estimated times, near-complete plays |

Full detail: [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md).

## Stack

- **iOS app:** SwiftUI, project generated with XcodeGen (`ios/project.yml`)
- **Backend:** Supabase (Postgres database, Auth, Edge Functions in TypeScript, scheduled jobs with pg_cron)
- **Login:** Sign in with Apple for everyone
- **Data sources:** ListenBrainz API, Apple Music API (MusicKit), iOS MediaPlayer library

## Repo layout

```
CLAUDE.md                 Instructions Claude Code reads every session
docs/
  ARCHITECTURE.md         How the system works (read this first)
  DEVELOPMENT_PLAN.md     Phases, tasks and "done" criteria
  SETUP_ACCOUNTS.md       Manual steps: Apple Developer, ListenBrainz, Supabase
  DECISIONS.md            Why things are the way they are
  prompts/                Ready-to-paste Claude Code prompts, one file per phase
ios/                      SwiftUI app (created in Phase 1)
supabase/                 Database migrations and Edge Functions (created in Phase 1)
scripts/                  Phase 1 data-check scripts
```

## How to work on this

1. Open the repo folder in VS Code (or Cursor) with the Claude Code extension.
2. Keep Xcode open for running the app on your iPhone.
3. Open the current phase file in `docs/prompts/` and paste the next prompt into Claude Code.
4. Start each prompt in plan mode (Shift+Tab) so you can read the plan before any code is written.
5. When a task is done, tick it off in `docs/DEVELOPMENT_PLAN.md` and commit.

Secrets never go in the repo. Copy `.env.example` to `.env` and fill it in locally.
