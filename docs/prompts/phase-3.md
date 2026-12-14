# Phase 3 prompts: iOS app

Goal: the real app. Test on your iPhone after every task. Before 3.5, it helps to sketch the screens (on paper or in a design tool) and paste a photo into Claude Code with the prompt.

## 3.1 App shell

```
Phase 3, task 3.1. Turn the probe app into the real app structure from docs/ARCHITECTURE.md
section 7 (keep the probe screen behind a debug menu). Add supabase-swift via Swift Package Manager
in project.yml, config from Local.xcconfig (Supabase URL + anon key), a SupabaseService, and a root
view that shows Onboarding when signed out and a tab bar (Feed, Me, Friends) when signed in. Add the
URL scheme listeningapp and Background Modes > Background fetch. Regenerate with xcodegen and tell me
how to run it. Tick 3.1 and commit.
```

## 3.2 Onboarding: sign in and Apple Music path

```
Phase 3, task 3.2. Build onboarding from docs/ARCHITECTURE.md sections 3.1 and 3.3: Sign in with Apple
with a nonce and Supabase signInWithIdToken, profile setup (username, display name, photo optional),
the source picker ("What do you listen on?" Spotify / Apple Music / both), then the Apple Music path:
MusicKit permission, get the music user token (developer token now comes from a
small Edge Function, apple-dev-token, for signed-in users), send it to apple-connect, media library
permission, first library upload.
Handle every "denied" case with a clear screen explaining why we need it. Tick 3.2 and commit.
```

## 3.3 Onboarding: Spotify path

```
Phase 3, task 3.3. Build the Spotify onboarding path from docs/ARCHITECTURE.md section 3.2:
a "Connect Spotify" screen with 3 short numbered steps (make a free ListenBrainz account, connect
Spotify in its settings, come back) and a button that opens listenbrainz.org in an
ASWebAuthenticationSession sheet (not ephemeral). Back in the app, a username field that calls
listenbrainz-connect with clear errors ("We couldn't find that username"). Then the check screen:
"Play any song on Spotify," polling listenbrainz-check every 10 seconds for up to 3 minutes, a green
check when a listen arrives, and after 3 minutes a "Continue anyway — it can take a while" button.
Tick 3.3 and commit.
```

## 3.4 Library sync service

```
Phase 3, task 3.4. Build LibrarySyncService: keeps the last uploaded counts locally, on app open and
in a BGAppRefreshTask (identifier in Info.plist) reads MPMediaQuery.songs(), sends only increases to
library-upload, and updates local state only after a successful response. Show "Last synced X min
ago" on the Me tab using my_connections(). Tell me how to trigger the background task from Xcode's
debugger to test it. Tick 3.4 and commit.
```

## 3.5 Person's week screen

```
Phase 3, task 3.5. Build the PersonWeek screen used for both me and friends: header with name,
period label ("Dec 7 – 13"), approximate minutes ("~1,850 min") and total plays; segmented tabs
Songs / Artists / Albums each showing the top 5 with artwork and play counts, "See all" expanding to
the full list; and an "All songs" list sorted by plays. Data from the RPCs only. Loading skeletons
and an empty state ("No listening yet this week"). Tick 3.5 and commit.
```

## 3.6 Week and month

```
Phase 3, task 3.6. Add a Week / Month toggle to PersonWeek and horizontal swiping back through past
periods (not past the user's join date, not into the future). The current week is labeled
"This week (so far)". Tick 3.6 and commit.
```

## 3.7 Feed and leaderboard

```
Phase 3, task 3.7. Build the Feed tab: a minutes leaderboard for this week at the top (rank, avatar,
name, minutes, up/down arrow vs. last week, me highlighted), then one card per friend for the most
recent completed week (top 5 songs + minutes), newest first; tapping a card opens their PersonWeek.
Pull to refresh. Uses get_feed and get_leaderboard. Tick 3.7 and commit.
```

## 3.8 Friends

```
Phase 3, task 3.8. Build the Friends tab: search by username, send request, incoming requests with
accept/decline, friends list, and a share sheet with an invite link (listeningapp://add/<username>
for now; the app handles it by opening that profile with an "Add" button). Tick 3.8 and commit.
```

## 3.9 Profile and settings

```
Phase 3, task 3.9. Me tab shows my own PersonWeek plus a settings screen: connected sources with
status and last sync, "Reconnect" when needs_reauth, "Connect Spotify" or "Connect Apple Music" to
add a second source (connect mode), edit profile, sign out, delete account (removes all my data).
Tick 3.9 and commit.
```

## 3.10 Polish pass

```
Phase 3, task 3.10. Go through every screen and list missing loading, empty and error states, then
fix them. Make sure no screen can show another user's listening times. Run on my phone with a fresh
install of both onboarding paths and give me a test checklist. Tick 3.10 and commit.
```

**Phase 3 check:** you and one friend (one Spotify, one Apple Music) onboard on real phones from a fresh install, add each other, and see each other's week.
