# Phase 4 prompts: TestFlight with friends

## 4.1 App Store Connect prep

```
Phase 4, task 4.1. Give me a checklist for creating the App Store Connect record and getting a first
TestFlight build out: app icon sizes (make a placeholder icon set if I don't have one), version and
build numbers in project.yml, privacy manifest (PrivacyInfo.xcprivacy) and App Privacy answers for
the data we collect (account info, music listening history, user id), export compliance, and the
TestFlight "What to Test" text. Make the code changes; list the clicks I do in App Store Connect.
Tick 4.1 and commit.
```

## 4.2 Analytics events

```
Phase 4, task 4.2. Add simple analytics without a third-party SDK: an events table (user_id,
name, props jsonb, created_at) with insert-only RLS for the owner, and a tiny Analytics.track() in
the app. Events: onboarding_step (step, path), onboarding_done (path), app_open, screen_view
(screen), sync_error (source). Then write SQL I can run for: onboarding completion by path, daily
opens, Monday opens, sync errors per day. Tick 4.2 and commit.
```

## 4.3 First external build

```
Phase 4, task 4.3. Walk me through archiving in Xcode, uploading, creating an external TestFlight
group with a public link, and submitting the first build for beta review. Flag anything in the app
that beta review might question (the Last.fm login is guideline 4.8; write a note for the reviewer
explaining that a Sign in with Apple path exists for Apple Music users and that Last.fm is how
Spotify listening data is connected). Tick 4.3.
```

## 4.4 to 4.6 During the test

```
Phase 4. It's day <N> of the friends test. Run the analytics queries and the sync health check
(connections by status, plays per user per day) and tell me: who got stuck in onboarding and where,
whose sync is broken, and the 3 most important fixes. Update the Phase 4 boxes in the plan.
```
