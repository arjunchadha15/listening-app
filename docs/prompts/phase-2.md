# Phase 2 prompts: backend pipeline

Goal: everything from Phase 1 runs on Supabase by itself, with privacy rules and real login functions. Your Mac scripts stop.

## 2.1 Move shared code into Edge Functions

```
Phase 2, task 2.1. Review supabase/functions/_shared/ (listenbrainz.ts, appleToken.ts, appleMusic.ts,
appleDiff.ts, enrich.ts) so it runs inside Supabase Edge Functions: secrets from Deno.env
(set with `supabase secrets set`), no file reads (APPLE_PRIVATE_KEY holds the .p8 contents),
Supabase client with the service-role key. Keep the Phase 1 scripts working by importing the same
modules. List the secrets I need to set and the exact commands. Tick 2.1 and commit.
```

## 2.2 Scheduled sync

```
Phase 2, task 2.2. Create Edge Functions sync-listenbrainz and sync-apple that run the Phase 1 sync logic
for every active connection of that source, then call enrichment for new tracks. One user failing
must not stop the others; on an Apple auth error or a missing ListenBrainz user set
connections.status = 'needs_reauth' and last_error.
Schedule both every 10 minutes with pg_cron + pg_net in a migration (store the function URL and a
cron secret in Vault, and have the functions reject calls without that secret). Explain pg_cron in
two sentences. Deploy, then show me the cron job list and the last 3 runs. Tick 2.2 and commit.
```

## 2.3 Library upload

```
Phase 2, task 2.3. Create the library-upload Edge Function. The app sends play-count increases
[{apple_song_id, old_count, new_count, last_played_at}]. Implement the A+B dedup rule from
docs/ARCHITECTURE.md section 2.2 (plays = max of API-seen plays and count increase per song per
sync window; timestamps as described). Authenticated users only, and only for their own user id.
Add unit tests for the dedup rule. Delete the TEMPORARY probe RPC from Phase 1 and update the probe
app to call this function instead. Tick 2.3 and commit.
```

## 2.4 Stats views and RPCs

```
Phase 2, task 2.4. In a migration, create the stats views and RPC functions from docs/ARCHITECTURE.md
section 5 (weeks Monday-Sunday in the user's timezone, calendar months). RPCs are security definer,
check the caller is the target user or an accepted friend, and never return played_at. Minutes
rounded to whole numbers. Then run get_period_summary and get_period_top (track, artist, album) for
my user for last week and show the results next to the Phase 1 report so I can check they match.
Tick 2.4 and commit.
```

## 2.5 Row-level security

```
Phase 2, task 2.5. Write RLS policies for every table per the table in docs/ARCHITECTURE.md
section 5. Then write an automated test (SQL or Deno) that creates two test users who are friends
and one stranger, and proves:
- a user can read their own plays
- a friend cannot select from plays, apple_snapshots or library_counts
- a friend gets aggregates through the RPCs, a stranger gets an error
- nobody but the owner can read connections, and tokens are never returned
Explain RLS in two sentences. Run the test and show the results. Tick 2.5 and commit.
```

## 2.6 Login functions

```
Phase 2, task 2.6. Build listenbrainz-connect, listenbrainz-check, apple-dev-token and apple-connect
exactly as in docs/ARCHITECTURE.md sections 3 and 6. All require a signed-in user and only act on
that user's own connections. listenbrainz-connect checks the username exists
(/1/user/{user}/listen-count), sets status 'waiting_first_play' until a listen arrives, and rejects a
username another user already connected. apple-dev-token returns a token valid for at most 1 hour.
Give me curl commands to test each one with my own account. Tick 2.6 and commit.
```

## 2.7 Token storage and reauth

```
Phase 2, task 2.7. Store Apple music user tokens in Supabase Vault, referenced by
connections.secret_ref, never in plain columns. Make sure no RPC or view returns them. Add the status
path end to end: what the sync functions set (needs_reauth, waiting_first_play, and a flag when a
ListenBrainz connection has had no new listens for 48 hours), and what the app will read (a small RPC
my_connections() returning source, status, last_synced_at, last_listen_at). Tick 2.7 and commit.
```

**Phase 2 check:** stop all Mac scripts, wait 48 hours, then ask Claude Code: "Show me my plays per day and per source for the last 3 days, and the cron run history." Plays should keep arriving.
