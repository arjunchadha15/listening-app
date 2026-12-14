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

1. **App ID:** developer.apple.com → Certificates, IDs & Profiles → Identifiers → + → App IDs. Bundle ID like `com.arjunchadha.listeningapp`. Turn on **Sign in with Apple**. Under App Services, turn on **MusicKit**.
2. **MusicKit key:** Keys → + → name it "MusicKit dev", check **Media Services (MusicKit, ShazamKit, Apple Music Feed)**, configure it with your Media ID if asked. Download the `.p8` file (you can only download it once). Note the **Key ID**.
3. **Team ID:** top right of the developer site, or Membership details.
4. **Sign in with Apple for Supabase:** follow Supabase's "Login with Apple" guide for native iOS. For native sign-in you mainly add your bundle ID as an authorized client ID in the Supabase Apple provider settings.

Save: Team ID, Key ID, `.p8` contents, bundle ID.

## 3. Last.fm

1. Make a personal Last.fm account if you don't have one.
2. Link Spotify: Last.fm → Settings → Applications → Spotify Scrobbling → Connect.
3. Play two songs on Spotify, then check your Last.fm profile shows them.
4. Create an API account at last.fm/api/account/create. Application name: the working name. Callback URL: leave blank for now (set it in Phase 2 to the `lastfm-callback` function URL).
5. Save the **API key** and **shared secret**.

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
