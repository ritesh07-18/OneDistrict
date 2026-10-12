# Supabase

Everything server-side: Edge Functions, the schema, seed data and the
diagnostic probes. **Read this before running any SQL.**

OneDistrict has no application server. Supabase provides Postgres, Auth,
Storage, Realtime and Edge Functions, and the Flutter client talks to it
directly over PostgREST and WebSocket, constrained by Row Level Security.

- [Folder layout](#folder-layout)
- [Migrations](#migrations)
- [Why order matters](#why-order-matters)
- [Seeds](#seeds)
- [Diagnostics](#diagnostics)
- [Rollback](#rollback)
- [Superseded](#superseded)
- [Edge Functions](#edge-functions)
- [Secrets](#secrets)
- [CLI setup](#cli-setup)

---

## Folder layout

```
supabase/
├── migrations/     numbered SQL — APPLY IN NUMERIC ORDER
├── seeds/          idempotent data loads, safe to re-run
├── diagnostics/    read-only probes; never part of a deploy
├── rollback/       emergency reversal scripts
├── superseded/     historical; do NOT apply
└── functions/      7 Edge Functions (Deno + TypeScript)
```

| Folder | Safe to run in setup? | Safe to re-run? |
| --- | --- | --- |
| `migrations/` | yes, in order | only if written idempotently — most are |
| `seeds/` | yes | yes, by design |
| `diagnostics/` | read-only, safe | yes |
| `rollback/` | **no** — reverses production data | no |
| `superseded/` | **no** — historical only | no |

---

## Migrations

Thirty-one numbered files, `001` through `031`. There is no migration runner and
no schema-diff tooling: the schema is the accumulated result of applying these
files in order to an empty project.

```bash
# one file
supabase db query --linked -f supabase/migrations/001_supabase_migration.sql

# or paste each into the Supabase SQL editor, in numeric order
```

### Rules

- **Never edit a migration that has already been applied.** Add a new numbered
  file. Editing an old one silently does nothing on a database that already ran
  it, and diverges fresh installs from production.
- **Number sequentially.** The next file is `032_*.sql`. Name it after the
  change (`032_grocery_x_setup.sql`), never `fix.sql` or `temp.sql`.
- **Write them to be re-runnable** — `CREATE TABLE IF NOT EXISTS`,
  `DROP POLICY IF EXISTS` before `CREATE POLICY`, `CREATE OR REPLACE FUNCTION` —
  so a partial failure can simply be retried.
- **Ship schema with code.** A PR that changes a table but omits its migration
  is not deployable.
- Use `numeric` for money, `timestamptz` for timestamps, and prefer a `CHECK`
  constraint over a Postgres `ENUM` (an `ALTER TYPE ... ADD VALUE` cannot run
  inside a transaction).

### Security conventions

Every `SECURITY DEFINER` function in this project follows the same shape, set
by `030_security_advisor_fix.sql`:

```sql
CREATE OR REPLACE FUNCTION public.example()
RETURNS …
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''      -- REQUIRED: blocks search_path hijacking
AS $fn$
  SELECT … FROM public.table …   -- fully schema-qualified
$fn$;

REVOKE ALL    ON FUNCTION public.example() FROM PUBLIC;
REVOKE ALL    ON FUNCTION public.example() FROM anon;
GRANT EXECUTE ON FUNCTION public.example() TO authenticated, service_role;
```

- Admin checks use `public.is_admin()` (reads `public.profiles.role`), never
  `raw_user_meta_data` or `auth.jwt() -> 'user_metadata'` — both are
  user-writable. Event RPCs use `public.event_is_admin()`.
- `public.profiles.role` is granted at column level so a client can write
  `name`, `phone` and `district` but **not** `role`. Changing a role requires
  `service_role`.
- Watch for recursive policies: a policy on a table that subqueries itself
  re-enters the policy and fails at runtime. Break the cycle with a
  `SECURITY DEFINER` helper — `027_grocery_store_policy_recursion_fix.sql`
  exists for exactly this.

---

## Why order matters

Several migrations redefine the same function, and one file was deliberately
**moved earlier** in the sequence:

`023_grocery_fix_all.sql` is a bundle of grocery repairs that the Razorpay and
payment migrations depend on. It originally sat at `029`; applying it after
them reverted their behaviour. It now runs at `023`, and everything after it
shifted up by one.

This is why the sequence looks non-obvious, and why **running migrations out of
order silently breaks features** rather than erroring. A file that "looks
already applied" may have been superseded — compare contents before restoring
anything.

Verify what a database actually has:

```sql
SELECT p.proname
FROM pg_proc p
JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname = 'public'
ORDER BY 1;
```

Cross-check against the RPC table in [`docs/api/README.md`](../docs/api/README.md).
Every `.rpc('…')` call site in `lib/` should have a matching `CREATE FUNCTION`.
Four did not, which is why `031_missing_rpcs_setup.sql` exists.

---

## Seeds

Idempotent by design — re-run whenever you need the data.

| File | Loads |
| --- | --- |
| `seeds/001_grocery_category_seed.sql` | Grocery category and subcategory tree |
| `seeds/002_event_ar_dandiya_night_seed.sql` | The AR Dandiya Night event and its ticket tiers |
| `seeds/chandan_price_list/000_…_seed.sql` | Price-list scaffolding |
| `seeds/chandan_price_list/001_…_part1.sql` … `006_…_part6.sql` | The price list, split into six parts |

The price list is split because the combined file exceeded the Supabase SQL
editor's statement size limit. **Run `000` first**, then `001`–`006` in order.

---

## Diagnostics

Read-only probes. Safe to run, never part of a deploy, never mutate data.

| File | Checks |
| --- | --- |
| `grocery_diag.sql` | Grocery tables, policies and row counts |
| `grocery_advance_diag.sql` | The order status-transition machine |
| `grocery_accept_probe.sql` | Whether a store can accept orders under current policy |
| `grocery_rpc_test.sql` | Round-trips the grocery RPCs |

These are the fastest way to tell "the app is broken" from "this one store's
data is wrong".

---

## Rollback

| File | Reverses |
| --- | --- |
| `rollback/security_advisor_rollback.sql` | The hardening in `030_security_advisor_fix.sql` |

**Read the whole script before running it.** Rolling back the security fix
re-opens the privilege-escalation holes that migration closed — in particular
`public.profiles.role` becomes client-writable again. Only do this to recover
from a migration that broke something, and re-apply `030` afterwards.

---

## Superseded

Kept for history and for reading what an approach used to be. **Do not apply.**

| File | Superseded by |
| --- | --- |
| `grocery_store_hours.sql` | inlined into the grocery migrations |
| `review_delete_fix.sql` | `002_review_fix.sql` |

---

## Edge Functions

Seven Deno functions. See [`docs/api/README.md`](../docs/api/README.md) for
request and response contracts.

| Function | Purpose |
| --- | --- |
| `razorpay-create-order` | Create a Razorpay order for a pending event booking |
| `razorpay-verify` | Verify the payment signature, confirm the booking |
| `grocery-create-order` | Create a Razorpay order for a pending grocery order |
| `grocery-verify` | Verify the signature, mark the grocery order paid |
| `send-notification` | Push a notification to a user or segment |
| `order-push-notify` | Push when an order changes |
| `auto-push-notifications` | Scheduled expiry / renewal reminders |

```bash
supabase functions deploy razorpay-verify
```

Functions use the **service-role** key, so they bypass RLS. Every line of
query in them is trusted — validate all input there.

---

## Secrets

Server-only values live as Supabase Edge Function secrets. **Never** in `.env`,
never in Dart, never in git.

| Secret | Needed by |
| --- | --- |
| `SUPABASE_URL`, `SUPABASE_ANON_KEY` | all functions |
| `SUPABASE_SERVICE_ROLE_KEY` | all functions — bypasses RLS |
| `RAZORPAY_KEY_SECRET` | the four payment functions |
| `FCM_SERVICE_ACCOUNT` | the three notification functions |

```bash
supabase secrets set RAZORPAY_KEY_SECRET=... FCM_SERVICE_ACCOUNT="$(cat fcm.json)"
```

`RAZORPAY_KEY_ID` is the publishable key **id** and belongs in `.env` — it is
the only Razorpay value the client sees. The secret never leaves the server.

The FCM service account is a JSON file; supply the entire file contents as the
secret value. Its local copy must be git-ignored (`.gitignore` covers
`**/service-role*.json` and `*.pem`, but store it outside the repo to be safe).

---

## CLI setup

The repo has no `supabase/config.toml`, so the CLI is used only against a
**linked cloud project**:

```bash
supabase login
supabase link --project-ref <your-project-ref>
supabase db query --linked -f supabase/migrations/<file>.sql
supabase secrets list
supabase functions list
```

For a local stack, `supabase init` generates the missing `config.toml` — that
file is intentionally not committed, since local ports and project ids are
per-developer.
