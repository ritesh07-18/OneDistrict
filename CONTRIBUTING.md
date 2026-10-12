# Contributing to OneDistrict

Thanks for helping out. This guide covers everything you need to get from a
fresh clone to a merged pull request without having to ask anyone.

For what the product *is*, read [`README.md`](README.md). For how it is put
together, read [`docs/architecture/README.md`](docs/architecture/README.md).

---

## 1. Local setup

### Prerequisites

- Flutter **3.44.x** / Dart **3.12** — `flutter --version`
- A Supabase project you can run SQL in
- Optional: Supabase CLI (remote queries only — this repo does not use a local
  Supabase stack)
- Optional: Node.js (only for one-off maintenance scripts under `tool/`)

### First run

```bash
git clone <your-remote-url> onedistrict
cd onedistrict
flutter pub get

cp .env.example .env          # PowerShell: Copy-Item .env.example .env
# edit .env and fill in SUPABASE_URL, SUPABASE_ANON_KEY, RAZORPAY_KEY_ID

# then apply the schema - see step 2
flutter run
```

### Environment setup rules

- `.env` is **git-ignored**. It holds only publishable values.
- `.env.example` is **committed** and holds only variable names with empty
  values. If you add a variable, add it to `.env.example` too.
- Server-only secrets (service-role key, Razorpay key secret, FCM service
  account) are set as **Supabase Edge Function secrets**, never in `.env` and
  never in Dart. See `supabase/README.md`.
- If you need a new build-time define, wire it through
  `lib/config/supabase_config.dart` so the `--dart-define` → `.env` fallback
  chain stays consistent, and add it to `tool/build_web.ps1`.

### Applying the database

Read [`supabase/README.md`](supabase/README.md) first. In short: run the files
in `supabase/migrations/` **in numeric order**. Several of them redefine the
same Postgres function, so running them out of order silently reverts features.

```bash
supabase db query --linked -f supabase/migrations/001_supabase_migration.sql
```

Seeds (`supabase/seeds/`) are idempotent — run them whenever you need the data.
Never run anything in `supabase/diagnostics/` or `supabase/rollback/` as part of
setup.

---

## 2. Folder conventions

```
lib/
├── main.dart          bootstrap only
├── app/               app shell: MaterialApp, providers, global gates
├── config/            runtime configuration
├── core/              cross-feature building blocks
├── l10n/              translations + language provider
└── features/<name>/   one folder per product feature
```

Inside a feature:

| Folder | Holds | Never holds |
| --- | --- | --- |
| `screens/` | A `StatelessWidget`/`StatefulWidget` the user navigates to | Supabase queries |
| `widgets/` | Reusable UI used by more than one screen *in this feature* | Feature-agnostic widgets |
| `models/` | Data classes mirroring database rows | Widgets |
| `services/` | Every Supabase query / RPC call for this feature | Widgets |
| `providers/` | Feature-scoped `ChangeNotifier`s | Widgets |
| `utils/` | Feature-local pure functions | Widgets |
| `constants/` | Feature-local constant data | Widgets |
| `admin/` | A feature's admin sub-area (e.g. `features/events/admin/`) | — |

### The two rules that matter

1. **`lib/core/` must never import from `lib/features/`.** `core` is the bottom
   layer. A `core` file that needs a screen belongs in `features/`.
2. **A widget used by two or more features lives in `lib/core/widgets/`.** A
   widget used by one feature lives in that feature's `widgets/`. Never duplicate
   a shared widget into a feature folder.

---

## 3. Naming conventions

| Kind | Convention | Example |
| --- | --- | --- |
| File | `snake_case.dart` | `business_card.dart` |
| Widget class | `PascalCase`, no suffix unless it *is* a widget type | `BusinessCard`, `GroceryStorefront` |
| Screen | `<Name>Screen` | `HomeScreen`, `ListingDetailsScreen` |
| Service | `<name>_service.dart` / class `<Name>Service` | `event_service.dart` → `EventService` |
| Provider | `<name>_provider.dart` | `grocery_cart_provider.dart` |
| Model | `PascalCase`, **no** `Model` suffix | `GroceryOrder`, `Event`, `CategoryItem` |
| Constant | `lowerCamelCase`, `const` | `kAdminEmail`, `allCategories` |
| Enum | `PascalCase` values | `UpdateStatus.force` |
| SQL table | `snake_case`, plural | `grocery_orders` |
| SQL migration | `NNN_snake_case_description.sql` | `031_add_listing_pinned_column.sql` |

Banned names: `abc.dart`, `test2.dart`, `newFile.dart`, `final.dart`,
`final2.dart`, `temp.dart`, `component1.dart`, `misc.dart`, `utils2.dart`. If
you cannot name something, that usually means the file does too much — split it.

---

## 4. Coding conventions

### Imports

Project code **always** uses absolute package imports:

```dart
// yes
import 'package:onedistrict/core/theme/app_colors.dart';

// no - breaks whenever a file moves
import '../../core/theme/app_colors.dart';
```

Order: `dart:` → `package:flutter/` → other third-party → `package:onedistrict/`.

### State management

`provider` with `ChangeNotifier`. Register app-wide providers in
`lib/app/app.dart` (`AppProviders`); register feature providers in that
feature's `screens/`. Do not add a second state-management package.

### Data access

- Every Supabase call lives in a `services/` file. Screens call services.
- Reads go through the `anon` key and are constrained by RLS. Never ship the
  service-role key to the client.
- Writes that must be trusted (order placement, status transitions, renewals)
  go through Postgres RPCs so the rules live in the database, not in Dart.
- Read caching goes through `core/cache/cache_service.dart`; invalidate by
  prefix when you write.

### Styling

- Colours come from `AppColors` (`lib/core/theme/app_colors.dart`). Do not
  inline `Color(0xFF...)` in a screen.
- Use `ResponsiveContent` / `ResponsiveLayout` from `core/widgets` for anything
  that must work on both phone and desktop web.

### Comments and documentation

- Comment the *why*, never the *what*. The code already says what it does.
- Any non-obvious class gets a short `///` doc comment explaining its role —
  this is the house style and most of the newer code already follows it.

### Translations

User-facing strings live in `lib/l10n/translations.dart` under both `en` and
`hi`. Adding a key to only one language silently falls back to the raw key. Use
`{placeholder}` tokens with `trWith()`; there is no compile-time checking, so
double-check the spelling.

---

## 5. Git workflow

### Branches

Branch off `main`; never commit directly to `main`.

| Type | Pattern | Use for |
| --- | --- | --- |
| Feature | `feature/<short-description>` | New capability |
| Fix | `fix/<short-description>` | Bug fix |
| Chore | `chore/<short-description>` | Refactor, deps, tooling |
| Hotfix | `hotfix/<short-description>` | Production-breaking fix |

Examples: `feature/grocery-min-order`, `fix/rls-recursion-grocery-shops`,
`chore/extract-listing-card-widget`.

### Commits

- One logical change per commit. Split unrelated cleanups out.
- Imperative, past-tense subject under ~72 chars, optionally scoped:
  `fix(grocery): stop RLS recursion on the grocery_shops policy`
- Add a body when the *why* is not obvious from the diff.

### Pull requests

Every PR must:

1. Be focused on one concern.
2. Pass `flutter analyze` with no **new** issues and `flutter test`.
3. Include a new numbered file in `supabase/migrations/` if the schema
   changed — and state its exact path and position in the order.
4. Describe **how it was verified** (device, web, which flows you clicked
   through).
5. Update `README.md` / `docs/` if you changed a convention, a public API or
   the project structure.

A PR that changes a table but ships no migration is not complete: the
migration is what actually deploys.

---

## 6. Testing

```bash
flutter test              # unit + widget tests in test/
flutter analyze           # static analysis
```

There is currently very little automated coverage, so **manual verification is
currently part of the definition of done**. When you touch a feature, click
through at least:

- the happy path,
- the logged-out path (the app is browse-first — most actions gate on
  `auth_gate.dart`),
- the admin path if you changed anything under `features/admin/` or
  `features/events/admin/`,
- the web build if you touched anything conditional-imported
  (`seo_tags*`, `ticket_transfer*`).

Add a test under `test/` for any pure logic you extract — services' pure
helpers, `CacheService` TTL behaviour, `UpdateService._compareVersions`, and the
grocery order-status rules are all good, cheap targets.

---

## 7. Common mistakes to avoid

| Mistake | Why it hurts | Do this instead |
| --- | --- | --- |
| Running the repo root as a website you also edit | The root is the Apache document root *and* the Flutter project root; a stray `test.dart` or screenshot is served publicly | Keep scratch files in `C:\...\Temp` or outside the repo |
| Adding a migration by editing an old one | The old file has already been applied somewhere; editing it creates drift nobody can detect | Add the next `NNN_*.sql` |
| Applying migrations out of order | `grocery_payment_gate` and `grocery_min_order_setup` both redefine `grocery_place_order`; wrong order silently removes the payment gate | Follow `supabase/README.md` exactly |
| Putting a secret in `.env.example` | It is committed | Keep `.env.example` value-free |
| `git add .` after a build | `build/`, `main.dart.js` and the root web bundle churn the diff enormously | Review `git status`; add build output paths to `.gitignore` first |
| Committing `.dart_tool/` or `build/` | Thousands of files, broken diffs | Already ignored — keep it that way |
| Supabase queries inside `build()` | Untestable, duplicated cache keys, hard to invalidate | Put them in `services/` |
| Duplicating a shared widget into a feature | Two copies drift | Promote it to `core/widgets/` |
| Using relative imports | Every file move becomes a cascade of `../../` fixes | Use `package:onedistrict/...` |
| Deleting a SQL file you don't understand | Migrations are history; some "fix" files look redundant but document a past outage | Move it to `supabase/superseded/` with a note, and explain it in the PR |

---

## 8. Code of conduct

Be respectful and constructive. Review the code, not the person. Assume good
intent, and ask before assuming.

---

## 9. Getting help

- **Architecture questions** → [`docs/architecture/README.md`](docs/architecture/README.md)
- **Database questions** → [`docs/database/README.md`](docs/database/README.md) and `supabase/README.md`
- **API questions** → [`docs/api/README.md`](docs/api/README.md)
- **Setup problems** → [`docs/setup/README.md`](docs/setup/README.md)
- **Still stuck?** Ask in the project's chat channel. Do not guess at a schema
  change — a wrong migration is far more expensive than a question.
