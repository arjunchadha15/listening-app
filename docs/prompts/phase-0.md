# Phase 0 prompts: setup

Do the manual steps in [SETUP_ACCOUNTS.md](../SETUP_ACCOUNTS.md) first. Then paste these into Claude Code one at a time.

## 0.1 Context check

```
Read CLAUDE.md, docs/ARCHITECTURE.md and docs/DEVELOPMENT_PLAN.md. Don't write any code.
Tell me in 5 bullets what we're building and what Phase 1 involves, then list anything
in the docs that looks unclear or contradictory.
```

## 0.2 Verify my setup

```
Check that my local setup is ready for Phase 1. Don't change any files except .env.example if a
variable is missing. Verify:
1. supabase, xcodegen, deno and gh are installed (print versions)
2. .env exists and every variable in .env.example has a non-empty value (print names only, never values)
3. .env is listed in .gitignore and is not tracked by git
4. supabase CLI is linked to a project (supabase projects list, show which is linked)
5. The Apple .p8 path in .env points to a file that exists and is outside the repo folder
Report a checklist with pass/fail and what to fix for each fail.
```

## 0.3 Tick off Phase 0

```
All Phase 0 checks pass. Tick the Phase 0 boxes in docs/DEVELOPMENT_PLAN.md, update the Status
line in README.md to "Phase 1", and commit with the message "phase-0: setup complete".
```
