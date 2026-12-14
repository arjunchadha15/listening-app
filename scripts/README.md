# Scripts

Phase 1 data-check scripts (Deno). They reuse code from `supabase/functions/_shared/` so the same logic moves into Edge Functions in Phase 2.

```bash
deno run --allow-env --allow-net --allow-read --env-file=.env scripts/<name>.ts
```
