# Account setup (Phase 0, manual)

Things only you can do, in a browser or Xcode. Save every key in your password manager. None of them go in git.

## 1. Tools on your Mac

```bash
# Homebrew, if you don't have it: https://brew.sh
brew install supabase/tap/supabase xcodegen deno gh
gh auth login
```

Plus: Xcode (App Store), VS Code with the Claude Code extension (or Cursor).

## 2. Apple Developer

Done on 2026-12-14:

- **App ID:** `com.arjunchadha.listeningapp`, with Sign in with Apple and MusicKit
- **Media ID:** `media.com.arjunchadha.listeningapp`, with MusicKit
- **MusicKit key:** "Listening App MusicKit", Key ID `KKK2LLP38M`, file `~/keys/AuthKey_KKK2LLP38M.p8`
- **Team ID:** `3DZUV94U4D` (REPPLE LLC)

Still to do:
1. **Sign in with Apple for Supabase:** follow Supabase's "Login with Apple" guide for native iOS. For native sign-in you mainly add your bundle ID as an authorized client ID in the Supabase Apple provider settings.

Save a backup of the `.p8` in your password manager.

## 3. ListenBrainz (free, no API key needed)

1. Go to listenbrainz.org and click Sign in. Choose **Sign up** to make a free MusicBrainz account (ListenBrainz uses it), then sign in to ListenBrainz with it.
2. Connect Spotify: ListenBrainz → Settings → Connect services (Music services) → Spotify → choose the option that records listens → approve on Spotify.
3. Play a few songs on Spotify. They can take a while to show up (sometimes over an hour). Check your ListenBrainz profile page.
4. Put your ListenBrainz username in `.env` as `ME_LISTENBRAINZ_USERNAME`.
5. Optional: copy your user token from ListenBrainz Settings into `.env` as `LISTENBRAINZ_TOKEN`. Reading listens works without it; it only identifies our app for rate limits.

## 4. Supabase

1. supabase.com → New project → name `listening-app-dev`, region US East, strong database password (save it).
2. Project Settings → API: save the **project URL**, **anon key**, **service-role key** (the service-role key is full admin access: never in the app, never in git).
3. Note the **project ref** (the part of the URL before `.supabase.co`).

## 5. Local repo

```bash
git clone https://github.com/arjunchadha15/<repo>.git
cd <repo>
cp .env.example .env      # fill in every value
supabase login
supabase link --project-ref <project ref>
```

Open the folder in VS Code and start Claude Code. First message: "Read CLAUDE.md and docs/ARCHITECTURE.md, then tell me in 5 bullets what we're building and what Phase 1 involves." That confirms it has the context.
