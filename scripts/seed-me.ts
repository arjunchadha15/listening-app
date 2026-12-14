// Creates (or finds) Arjun's Phase 1 stand-in auth user and profile.
//
// Phase 1 only: everyone will sign in with Apple in Phase 3; this account uses a
// placeholder email that is never sent mail. See docs/DECISIONS.md.
//
// Run: deno run --allow-env --allow-net --allow-read --env-file=.env scripts/seed-me.ts
// Safe to run more than once.

import { createClient } from "npm:@supabase/supabase-js@2";

function env(name: string): string {
  const value = Deno.env.get(name);
  if (!value) throw new Error(`Missing ${name} in .env`);
  return value;
}

const username = env("ME_USERNAME");
const timezone = env("ME_TIMEZONE");
const email = `${username}@seed.invalid`;

// Validate the time zone name before writing it (week math depends on it).
try {
  new Intl.DateTimeFormat("en-US", { timeZone: timezone });
} catch {
  throw new Error(`ME_TIMEZONE "${timezone}" is not a valid IANA time zone`);
}

const supabase = createClient(env("SUPABASE_URL"), env("SUPABASE_SERVICE_ROLE_KEY"), {
  auth: { persistSession: false, autoRefreshToken: false },
});

// 1. Auth user: reuse an existing one with this email, otherwise create it.
async function findUserId(): Promise<string | null> {
  for (let page = 1; ; page++) {
    const { data, error } = await supabase.auth.admin.listUsers({ page, perPage: 200 });
    if (error) throw error;
    const match = data.users.find((u) => u.email === email);
    if (match) return match.id;
    if (data.users.length < 200) return null;
  }
}

let userId = await findUserId();
if (userId) {
  console.log(`Auth user already exists: ${userId}`);
} else {
  const { data, error } = await supabase.auth.admin.createUser({
    email,
    email_confirm: true,
    user_metadata: { seed: true, username },
  });
  if (error) throw error;
  userId = data.user.id;
  console.log(`Created auth user: ${userId}`);
}

// 2. Profile row (upsert so re-runs update the time zone if it changed).
const { data: profile, error: profileError } = await supabase
  .from("profiles")
  .upsert({ id: userId, username, timezone }, { onConflict: "id" })
  .select("id, username, timezone, created_at")
  .single();
if (profileError) throw profileError;

console.log("Profile:", profile);
