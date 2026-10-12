<div align="center">

# OneDistrict

**One app for an entire district.**

Listings · Local business directory · Grocery ordering · Events & ticketing

[![Flutter](https://img.shields.io/badge/Flutter-3.44-02569A?logo=flutter&logoColor=white)](https://docs.flutter.dev)
[![Dart](https://img.shields.io/badge/Dart-3.12-0175C2?logo=dart&logoColor=white)](https://dart.dev)
[![Supabase](https://img.shields.io/badge/Supabase-PostgreSQL%2017-3ECF8E?logo=supabase&logoColor=white)](https://supabase.com)

</div>

---

## What is OneDistrict?

OneDistrict is a single super app that gives one district everything its
residents need day to day. Instead of a dozen disconnected local apps, residents
get one place to:

- **Discover local businesses** — properties, vehicles, shops and services, with
  photos, ratings, contact details and an expiry-based listing system.
- **Order groceries** — browse a store's catalogue, build a cart, pay online or
  on delivery, and track the order from accepted to delivered. Store owners get
  their own console.
- **Book event tickets** — Dandiya/Garba nights and local events, with online
  payment, a digital QR ticket, and a scanner for the gate.
- **Stay informed** — home banners, in-app notifications, force-update gating,
  a suggestion centre, and a full English/Hindi interface.

It ships as a **single Flutter codebase** for **Android, iOS and the web**. The
web build at [onedistrict.in](https://onedistrict.in) is the primary surface for
most users; the mobile apps add push notifications, QR scanning and native
payments.

### Audience

| Audience | What they use it for |
| --- | --- |
| Residents | Browse listings, order groceries, book tickets |
| Business owners | Pay to keep a listing active, run a grocery store |
| Store owners (`store_owner`) | Manage catalogue, accept and fulfil orders |
| Event organisers (`admin` on an event) | Create events, ticket types, scan tickets |
| OneDistrict admins | Approve listings, broadcast notifications, moderate |

---

## Core Features

| Feature | Where it lives | What it does |
| --- | --- | --- |
| **Listings** | `lib/features/listings`, `categories`, `search`, `businesses`, `properties`, `services`, `vehicles` | Directory of local businesses with categories, keyword search, image gallery, reviews, ratings and a paid-expiry renewal flow |
| **Grocery** | `lib/features/grocery` | Storefront, catalogue, cart, checkout (Razorpay UPI / COD), order lifecycle RPCs, delivery tracking, store-owner console, shopping-list upload |
| **Events** | `lib/features/events` | Event browse, ticket-type selection, Razorpay checkout, digital QR ticket, share/download, admin event + booking + scanner + reports |
| **Auth** | `lib/features/auth` | Phone-number sign-in (synthetic email), sign-up, forgot password, admin password reset |
| **Admin** | `lib/features/admin` | Listing approval, banner manager, home-section editor, notification centre, analytics, reviews, suggestions, vendor/store management, image recompression |
| **Profile** | `lib/features/profile` | Account, my listings, my orders, my tickets, about, privacy policy, terms, account deletion |
| **Home** | `lib/features/home` | Banner carousel, configurable home sections, featured listings, greeting, SEO tags |
| **Platform** | `lib/core`, `lib/app`, `lib/config`, `lib/l10n` | Theme, in-memory cache, FCM push, realtime notifications, update gating, i18n, config |

---

## Tech Stack

| Layer | Technology |
| --- | --- |
| **Frontend** | Flutter 3.44 / Dart 3.12, Material 3, `provider` for state |
| **State management** | `provider` (`ChangeNotifier` + `MultiProvider`) |
| **Backend / API** | Supabase — PostgREST, Realtime, Auth, Storage, Edge Functions (Deno) |
| **Database** | Supabase PostgreSQL 17, Row Level Security on every user-facing table |
| **Authentication** | Supabase Auth (email/password) with a synthetic `<phone>@onedistrict.app` email; phone numbers are the user-facing identity |
| **Authorization** | Postgres RLS + `public.is_admin()`; admin gate is database-controlled, not client-asserted |
| **Storage** | Supabase Storage buckets: `listings`, `grocery-products`, `grocery-lists` |
| **Payments** | Razorpay (UPI / cards) for grocery orders and event tickets; order creation + signature verification run in Edge Functions |
| **Push notifications** | Firebase Cloud Messaging + `flutter_local_notifications` for the local daily fallback |
| **Payments/QR** | `razorpay_flutter` (checkout), `qr_flutter` + `mobile_scanner` (tickets) |
| **i18n** | Hand-rolled `Map`-based translations, English + Hindi |
| **Images** | `cached_network_image`, `flutter_image_compress` (upload), `image_picker` |
| **Hosting** | Hostinger (Apache) for the web build; Google Play / App Store for mobile |
| **Local tooling** | Supabase CLI (remote `db query` only — no local stack), PowerShell build script |

---

## Project Structure

```
onedistrict/
├── lib/                       # All Dart application code
│   ├── main.dart              # Bootstrap ONLY: env, Supabase, runApp, Firebase
│   ├── app/                   # App shell: MaterialApp, providers, global gates
│   ├── config/                # Runtime configuration read from env / --dart-define
│   ├── core/                  # Cross-feature building blocks (see below)
│   ├── l10n/                  # Translations + the language provider
│   ├── features/              # One folder per product feature
│   └── ...
├── supabase/
│   ├── functions/             # Edge Functions (Deno/TypeScript)
│   ├── migrations/            # Numbered SQL migrations — APPLY IN ORDER
│   ├── seeds/                 # Idempotent data loads, safe to re-run any time
│   ├── diagnostics/           # Read-only probes; never part of a deploy
│   ├── rollback/              # Emergency reversal scripts
│   ├── superseded/            # Historical, do NOT apply
│   └── README.md              # ← read this before running any SQL
├── assets/                    # Images bundled into the app
├── test/                      # Flutter tests
├── tool/                      # Build scripts (build_web.ps1)
├── web/                       # Web shell SOURCE (index.html, manifest, icons)
├── docs/                      # ← technical documentation
│   ├── architecture/          # how it is built, data flow, auth flow
│   ├── api/                   # Edge Functions, RPCs, PostgREST surfaces
│   ├── database/              # tables, relationships, RLS, storage buckets
│   ├── setup/                 # first-run verification + troubleshooting
│   └── deployment/            # web/Android/iOS release procedures
├── privacy-policy/            # Static legal page (crawlable, no JS needed)
├── delete-account/            # Static legal page
├── index.html, main.dart.js,  # ← these are the DEPLOYED web bundle.
│   canvaskit/, icons/, …      #   The repo root IS the web document root.
│                               #   Do not delete or "clean up" them.
├── android/ ios/ linux/ macos/ windows/   # Generated platform runners
├── .env.example               # Template for local secrets — copy to .env
├── pubspec.yaml               # Dependencies
└── README.md
```

### `lib/` in detail

| Path | Purpose |
| --- | --- |
| `lib/main.dart` | Start-up sequencing. Nothing else. |
| `lib/app/` | `OneDistrictApp` (the `MaterialApp`), the provider tree, the navigator key, and the two app-wide gates: `ForceUpdateGate` and `NotificationListenerWrapper`. |
| `lib/config/` | `supabase_config.dart` — resolves Supabase URL, anon key and the Razorpay key id from `--dart-define` first, then `.env`. |
| `lib/l10n/` | `translations.dart` (all EN/HI strings) and `LanguageProvider`. |
| `lib/core/cache/` | `CacheService` — process-lifetime in-memory query cache with TTL and prefix invalidation. |
| `lib/core/constants/` | `app_constants.dart` (admin identity, auth email domain) and `categories.dart` (the shipped category catalogue + lookup helpers). |
| `lib/core/models/` | `CategoryItem` — shared domain models used by more than one feature. |
| `lib/core/services/` | Only genuinely cross-cutting services: FCM, realtime notification dispatch, app-update checks, local notification scheduling, image upload helpers. |
| `lib/core/theme/` | `AppColors` (the palette) and `appLightTheme()` / `appDarkTheme()`. |
| `lib/core/utils/` | Small pure helpers: image URL handling, contact actions, greetings, error text, SEO tags. |
| `lib/core/widgets/` | Shared UI: `ResponsiveContent`, `ImagePlaceholder`, `RatingBadge`, `GoldenStrip`, `AppBackground`. |
| `lib/features/<name>/` | Everything specific to one feature. |

### Feature anatomy

Every feature follows the same shape. Only the folders that are actually needed
are created:

```
lib/features/grocery/
├── screens/       # UI the user navigates to
├── widgets/       # UI reused *within* this feature
├── models/        # Feature data classes
├── services/      # Supabase queries / RPCs for this feature
├── providers/     # Feature-scoped ChangeNotifiers
├── utils/         # Feature-local helpers
└── constants/     # Feature-local constant data
```

**The rule:** if a widget is used by two or more features it belongs in
`lib/core/widgets/`. If a service touches one feature's tables it belongs in
that feature. `lib/core/` must never import from `lib/features/`.

### Where to look for things

| Question | Answer |
| --- | --- |
| Where is the Home screen? | `lib/features/home/screens/home_screen.dart` |
| Where is authentication? | `lib/features/auth/` (`screens/`, `providers/`, `utils/auth_gate.dart`) |
| Where is the business listing logic? | `lib/features/listings/` + `lib/features/categories/` |
| Where are the API calls? | The owning feature's `services/` folder — never in `screens/` |
| Where are reusable components? | `lib/core/widgets/` |
| Where are database operations? | Supabase Postgres behind RLS; the SQL lives in `supabase/migrations/` |
| Where are types? | `models/` inside the feature that owns them, `lib/core/models/` if shared |
| Where are assets? | `assets/images/` (bundled in the app), `assets/icon/app_icon.png` (launcher-icon source), `icons/` + `logo.png` + `favicon.png` at the repo root (PWA + web shell) |
| Where is configuration? | `lib/config/`, `lib/core/constants/`, `.env` (local, git-ignored) |
| Where is documentation? | `docs/`, and this file |

---

## Getting Started

### Prerequisites

- **Flutter 3.44.x** with Dart 3.12 (`flutter --version`). The repo pins
  `sdk: ^3.12.0` in `pubspec.yaml`.
- A **Supabase project** you have SQL-editor access to.
- Optional: the **Supabase CLI** if you intend to run migrations remotely.
- Optional: **Node.js** — only needed for the one-off maintenance scripts.

### 1. Clone the repository

```bash
git clone <your-remote-url> onedistrict
cd onedistrict
```

### 2. Install dependencies

```bash
flutter pub get
```

### 3. Configure environment variables

```bash
cp .env.example .env      # macOS / Linux / Git Bash
Copy-Item .env.example .env   # PowerShell
```

Then fill in `.env`:

```dotenv
SUPABASE_URL=https://<project-ref>.supabase.co
SUPABASE_ANON_KEY=<your-anon-key>
RAZORPAY_KEY_ID=<your-razorpay-key-id>
```

`.env` is git-ignored. `.env.example` is committed and contains **no real
values** — never put a secret in it.

> `pubspec.yaml` declares `.env` as a bundled asset, so a missing `.env` will
> fail the build. Create it before the first `flutter run`.

### 4. Apply the database schema

The schema is applied by running the numbered SQL files in
`supabase/migrations/` **in filename order**, either in the Supabase SQL Editor
or with the CLI:

```bash
supabase db query --linked -f supabase/migrations/001_supabase_migration.sql
```

**Read [`supabase/README.md`](supabase/README.md) first** — several migrations
supersede earlier function bodies, so order matters. Seeds in
`supabase/seeds/` are idempotent and can be run at any time afterwards.

### 5. Start the development server

```bash
flutter run                 # attached device / emulator
flutter run -d chrome       # web
```

### 6. Build for production

```bash
# Mobile
flutter build apk --release
flutter build appbundle --release     # Play Store
flutter build ipa --release          # iOS

# Web — USE THE SCRIPT, NOT A PLAIN `flutter build web`
pwsh tool/build_web.ps1
```

`tool/build_web.ps1` bakes `SUPABASE_URL`, `SUPABASE_ANON_KEY` and
`RAZORPAY_KEY_ID` into the bundle as `--dart-define` values. A plain
`flutter build web --release` ships an empty config and the site renders a
**blank white screen**. See [`docs/deployment/README.md`](docs/deployment/README.md).

---

## Environment Variables

| Variable | Required | Where it is used | Safe to ship to the client? |
| --- | --- | --- | --- |
| `SUPABASE_URL` | yes | `lib/config/supabase_config.dart` | yes |
| `SUPABASE_ANON_KEY` | yes | `lib/config/supabase_config.dart` | yes (RLS is the boundary) |
| `RAZORPAY_KEY_ID` | yes, for payments | `lib/config/supabase_config.dart` | yes (publishable key) |
| `SUPABASE_SERVICE_ROLE_KEY` | server only | Supabase Edge Functions | **NO** — bypasses RLS |
| `RAZORPAY_KEY_SECRET` | server only | `razorpay-create-order`, `razorpay-verify`, `grocery-create-order`, `grocery-verify` | **NO** |
| `FCM_SERVICE_ACCOUNT` | server only | Push Edge Functions | **NO** |

**Resolution order in the client:** `--dart-define` → `.env` asset → empty
string. Web builds *must* use `--dart-define` because the Hostinger host returns
HTTP 403 for the bundled `.env` asset.

`.gitignore` ignores `.env`, `.env.*` and every credential-shaped file, while
explicitly re-including `.env.example`. Never commit a real value.

---

## Development Guidelines

### Imports

**Always use absolute `package:onedistrict/...` imports for project code.**

```dart
// correct - survives any file move
import 'package:onedistrict/core/theme/app_colors.dart';

// wrong - breaks the moment a file moves one level
import '../../core/theme/app_colors.dart';
```

Third-party packages use their own `package:` URIs, and `dart:` for the SDK.
Group imports: Flutter/Dart first, third-party packages, then project imports.

### Naming

| Kind | Convention | Example |
| --- | --- | --- |
| File / widget | `snake_case.dart`, class `PascalCase` | `business_card.dart` → `BusinessCard` |
| Screen | `<Name>Screen` | `HomeScreen`, `BusinessDetailsScreen` |
| Service | `<name>_service.dart`, class `<Name>Service` | `grocery_service.dart` → `GroceryService` |
| Provider | `<name>_provider.dart` or `<name>_controller.dart` | `grocery_cart_provider.dart` |
| Model | `PascalCase`, no `Model` suffix | `GroceryOrder`, `Event` |
| Constant | `lowerCamelCase`, `const` | `kAdminEmail`, `allCategories` |
| Database table | `snake_case`, plural | `grocery_orders` |

Never name a file `test2.dart`, `final.dart`, `newFile.dart`, `component1.dart`
or `temp.dart`. If you cannot name something, that is a design signal.

### Adding a feature

1. `lib/features/<feature>/` with the folders you actually need.
2. Put Supabase access in `services/`, never in a `screens/` file.
3. Push it from an existing screen with `Navigator.push` + `MaterialPageRoute`
   (this codebase uses imperative navigation, not named routes).
4. If it needs a new table or RPC, add a **new** numbered file in
   `supabase/migrations/` — never edit a migration that has already been run.

### Before you open a pull request

```bash
flutter pub get
flutter analyze        # must not introduce new issues
flutter test
```

---

## Git Workflow

- **Branch off `main`.** Never commit straight to `main`.
- **Branch naming:**
  - `feature/<short-description>` — new capability
  - `fix/<short-description>` — bug fix
  - `chore/<short-description>` — tooling, deps, refactors
  - `hotfix/<short-description>` — production-breaking fix
  - Example: `feature/grocery-min-order`, `fix/rls-recursion-on-grocery-shops`
- **Commits:** small and atomic; write the imperative subject in the past tense
  and explain *why* in the body when it is not obvious.
  `fix(grocery): stop RLS recursion on grocery_shops policy`
- **Pull requests:** open against `main`, keep them focused on one concern, and
  describe what changed, how it was verified, and any SQL migration that must be
  run (with its exact path and order).
- **Schema changes ship with the code.** A PR that changes a table must include
  the new migration file; if it is not in the PR, it is not deployed.
- **Review:** every PR needs at least one review plus a green `flutter analyze`
  and `flutter test` before merge.

See [`CONTRIBUTING.md`](CONTRIBUTING.md) for the full contributor guide.

---

## Deployment

The web app is deployed by building with `tool/build_web.ps1` and copying
`build/web/*` into the **repository root**, which is the Apache document root
on Hostinger.

> **Important:** the repository root doubles as the deployed web document root.
> The build output (`index.html`, `main.dart.js`, `flutter*.js`, `canvaskit/`,
> `icons/`, `favicon.png`, `manifest.json`, `version.json`, `robots.txt`,
> `sitemap.xml`, `.htaccess`) is intentionally tracked. Do not "clean it up" —
> see [`docs/deployment/README.md`](docs/deployment/README.md).

Full instructions, including the SEO shell and the static privacy-policy /
account-deletion pages, are in
[`docs/deployment/README.md`](docs/deployment/README.md).

---

## Documentation

| Document | Contents |
| --- | --- |
| [`CONTRIBUTING.md`](CONTRIBUTING.md) | Local setup, conventions, PR expectations |
| [`docs/architecture/README.md`](docs/architecture/README.md) | How the app is put together, data flow, auth flow |
| [`docs/api/README.md`](docs/api/README.md) | Edge Functions, RPCs and PostgREST surfaces |
| [`docs/database/README.md`](docs/database/README.md) | Tables, relationships, RLS, storage buckets |
| [`docs/setup/README.md`](docs/setup/README.md) | First-run setup and troubleshooting |
| [`docs/deployment/README.md`](docs/deployment/README.md) | Web, Android and iOS release procedures |
| [`supabase/README.md`](supabase/README.md) | Migration order, seeds, diagnostics, rollback |
| [`CHANGELOG.md`](CHANGELOG.md) | Release history |

---

## Security

If you find a vulnerability, **do not open a public issue**. Report it directly
to the maintainer.

Things that must never enter this repository:

- Supabase **service-role** keys
- Razorpay **key secrets**
- Firebase service-account JSON
- Private keys, keystores, passwords, tokens

The client ships only publishable values (`SUPABASE_ANON_KEY`,
`RAZORPAY_KEY_ID`); authorization is enforced by Postgres Row Level Security.
Admin privilege is derived from `public.profiles.role` via `public.is_admin()`,
not from anything the client can set.
