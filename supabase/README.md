# Supabase

- `migrations/`: every database change, applied with `supabase db push`
- `functions/<name>/index.ts`: Edge Functions, deployed with `supabase functions deploy <name>`
- `functions/_shared/`: code shared by functions and by the Phase 1 scripts

Created in Phase 1, task 1.1. See docs/ARCHITECTURE.md sections 4 to 6.
