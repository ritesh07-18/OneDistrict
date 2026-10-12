# Setup and troubleshooting

First-run verification and the failure modes that actually happen. For the
contributor workflow and conventions, read
[`CONTRIBUTING.md`](../../CONTRIBUTING.md). For a description of the product,
read [`README.md`](../../README.md).

- [Prerequisites](#prerequisites)
- [First run](#first-run)
- [Verify the install](#verify-the-install)
- [Database setup](#database-setup)
- [Troubleshooting](#troubleshooting)
- [Platform-specific setup](#platform-specific-setup)

---

## Prerequisites

| Tool | Version | Required |
| --- | --- | --- |
| Flutter | 3.44.x with Dart 3.12 | yes — `pubspec.yaml` pins `sdk: ^3.12.0` |
| Supabase project | — | yes, with SQL-editor access |
| Supabase CLI | recent | only to run migrations/seeds remotely |
| Node.js | — | only for `server.js`, the local site preview |

Check with `flutter --version`.

---

## First run

```bash
git clone <your-remote-url> onedistrict
cd onedistrict
flutter pub get

cp .env.example .env          # PowerShell: Copy-Item .env.example .env
# edit .env — SUPABASE_URL, SUPABASE_ANON_KEY, RAZORPAY_KEY_ID

flutter run                   # apply the schema first, see below
```

### About `.env`

`.env` is **git-ignored** and must be created locally. It is a required
prerequisite, not an optional convenience: `pubspec.yaml` declares `.env` as a
bundled asset, so a build without it fails.

The values it holds are all publishable. The service-role key, the Razorpay
**key secret** and the FCM service account are never in `.env` — they are
Supabase Edge Function secrets. See
[Environment Variables](../../README.md#environment-variables).

If you add a variable, add it to `.env.example` too — that file is the
committed template and must never contain a real value.

---

## Verify the install

Work through this list. Each step isolates one layer, so the first failure tells
you which layer is broken.

**1. Dependencies resolve**

```bash
flutter pub get
flutter analyze      # expect 0 errors
```

**2. The app boots to the splash, not a white screen**

```bash
flutter run
```

**3. It can reach Supabase** — the home screen loads listings and categories
from the network rather than showing an empty state.

**4. Login works.** Type a phone number that has an account and the password.
This specifically exercises `check_phone_exists`; see the failure mode below.

**5. Migrations are applied.** In the Supabase SQL editor:

```sql
-- every function the client calls must exist
SELECT p.proname
FROM pg_proc p
JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname = 'public'
ORDER BY 1;
```

Cross-check the list against the RPC table in
[`docs/api/README.md`](../api/README.md). Any function listed there as `⚠
missing` must be present after applying `031_missing_rpcs_setup.sql`.

**6. Seeds are loaded** (needed for categories, the AR Dandiya Night event, and
the grocery price list):

```bash
supabase db query --linked -f supabase/seeds/001_grocery_category_seed.sql
```

---

## Database setup

Read [`supabase/README.md`](../../supabase/README.md) first.

**Apply the migrations in numeric order, `001` through `031`.** Order matters:
several migrations redefine the same Postgres function, so running them out of
order silently reverts features. That is exactly why `023_grocery_fix_all.sql`
sits before the Razorpay and payment migrations rather than at the end.

```bash
supabase db query --linked -f supabase/migrations/001_supabase_migration.sql
# … through 031
```

Or paste each file into the SQL editor in order.

Seeds in `supabase/seeds/` are idempotent — re-run them whenever you need the
data. Never run `supabase/diagnostics/` or `supabase/rollback/` as part of
setup; those are read-only probes and emergency reversals.

### If the schema is behind the code

A function the client calls does not exist in the database. Compare the
`.rpc('…')` call sites in `lib/` against `CREATE FUNCTION` in the migrations.
Four such gaps were found and fixed in
`031_missing_rpcs_setup.sql`; if you add a call without a migration, you will
recreate the problem.

---

## Troubleshooting

### The web app is a blank white screen

Almost always a build made without the script. `pubspec.yaml` bundles `.env` as
an asset, and Hostinger serves that asset with **HTTP 403**, so the client
resolves an empty Supabase URL and throws during start-up.

```bash
pwsh tool/build_web.ps1          # bakes config via --dart-define
Copy-Item build\web\* . -Recurse -Force -Exclude .last_build_id
```

Never ship a plain `flutter build web --release`. Details in
[`docs/deployment/README.md`](../deployment/README.md).

### Login fails for every phone number

`check_phone_exists` does not exist in the database. It runs before
`signInWithPassword` on every login attempt, so a missing function breaks login
entirely. Apply `031_missing_rpcs_setup.sql`.

The same applies to the admin store-vendor screen, which calls
`admin_store_vendors`, `admin_search_users` and
`admin_assign_store_owner`.

### `flutter build` fails with "no file or variants found for asset: .env"

`.env` does not exist. Copy it from the template:

```bash
cp .env.example .env
```

### `flutter build` fails with "Target of URI doesn't exist: 'app/app.dart'"

A stale import survived a file move. Use absolute imports —
`package:onedistrict/…` — never relative paths. Run
`dart fix --apply` or fix the import by hand; the compiler lists every broken
one at once.

### RLS denies a query that should work

Check, in order:

1. Is the caller authenticated? (`auth.uid()` is null for an anon client.)
2. Does the policy's `TO` clause include that role? A policy scoped
   `TO authenticated` silently matches nothing for `anon`.
3. Is the query recursive? A policy on a table that subqueries **itself**
   re-enters the policy and fails at runtime. Break the cycle with a
   `SECURITY DEFINER` helper — see `027_grocery_store_policy_recursion_fix.sql`.
4. Is it a table-level grant problem rather than a policy problem? Check
   `GRANT`/`REVOKE` in `030_security_advisor_fix.sql`, which moved
   `public.profiles` to column-level grants.

### An admin action says "Not authorised"

Admin privilege comes from `public.profiles.role` via `public.is_admin()`.
Since `030_security_advisor_fix.sql`, `role` cannot be written by the client at
all — it requires `service_role`. Set it once from the SQL editor:

```sql
UPDATE public.profiles SET role = 'admin'
WHERE id = (SELECT id FROM auth.users WHERE email = '7398500509@onedistrict.app');
```

Event admin actions additionally accept the hardcoded admin email via
`public.event_is_admin()`.

### Push notifications do not arrive on Android

1. `android/app/google-services.json` must exist (it is git-ignored).
2. The device must have a `device_tokens` row — the app registers on launch.
3. `FCM_SERVICE_ACCOUNT` must be set as an Edge Function secret.
4. Web is expected to have no push at all: `lib/main.dart` returns early when
   `kIsWeb` is true, so Firebase is never initialised on web.

### The app is stuck on an old version after a release

The service worker checks `version.json`. Do not put a long-lived cache header
on the app shell — `.htaccess` already sets `no-cache` for `index.html`,
`flutter_bootstrap.js`, `flutter_service_worker.js`, `version.json` and
`main.dart.js`. Confirm you copied the new `build/web/` over the repository
root, since the root **is** the deployed site.

### `git status` shows deleted migrations

The repository root doubles as the web document root and the migration set has
been renumbered more than once. If a migration looks deleted, check whether it
was renumbered:

```bash
git status --short -- supabase/migrations
```

Never "restore" a migration that a later one supersedes — compare the file
contents before deciding.

---

## Platform-specific setup

### Android

`android/app/google-services.json` and `android/key.properties` are
git-ignored; both must exist locally to build. `key.properties` needs
`storeFile`, `storePassword`, `keyAlias` and `keyPassword`.

### iOS

Build from macOS with Xcode signing configured.
`ios/Runner/GoogleService-Info.plist` is git-ignored and must be supplied
locally. Push requires the APNs key uploaded to the Firebase project.

### Web

```bash
pwsh tool/build_web.ps1
node server.js        # optional local preview on :8080
```

`server.js` is a local convenience only — it is not what serves production.
Hostinger serves the repository root directly. See
[`docs/deployment/README.md`](../deployment/README.md).
