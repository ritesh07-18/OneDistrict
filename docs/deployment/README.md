# Deployment

How OneDistrict actually ships. Read this before adding or removing any
root-level web file.

- [The one thing to understand first](#the-one-thing-to-understand-first)
- [Web (Hostinger)](#web-hostinger)
- [Why plain `flutter build web` breaks the site](#why-plain-flutter-build-web-breaks-the-site)
- [Root-level files that must stay tracked](#root-level-files-that-must-stay-tracked)
- [Static legal pages](#static-legal-pages)
- [SEO shell](#seo-shell)
- [Android](#android)
- [iOS](#ios)
- [Database migrations](#database-migrations)
- [Edge Function secrets](#edge-function-secrets)
- [Maps and location (Mapbox)](#maps-and-location-mapbox)
- [Post-deploy checklist](#post-deploy-checklist)

---

## The one thing to understand first

**The repository root is the web document root.**

Hostinger serves this repository's root directory directly as the website. That
means the Flutter build output is committed at the root rather than living in
`build/`, and `.gitignore` deliberately does *not* ignore it.

```
repo root/
├── index.html            <- served as https://onedistrict.in/
├── main.dart.js          <- the app
├── flutter_bootstrap.js
├── flutter_service_worker.js
├── flutter.js
├── canvaskit/            <- Flutter web renderer
├── icons/                <- PWA icons (referenced by manifest.json)
├── favicon.png  logo.png  manifest.json
├── version.json          <- service-worker update check
├── robots.txt  sitemap.xml
├── .htaccess             <- Apache config
├── privacy-policy/       <- static legal page
├── delete-account/       <- static legal page
└── server.js             <- local preview server ONLY
```

This is unusual, and it is the single most important thing to know before
touching this repository. `build/web/` is *not* the deployed copy — the root is.

---

## Web (Hostinger)

Always build with the script. It refuses to run without the required values so
a misconfigured bundle can never be published.

```powershell
pwsh tool/build_web.ps1
```

The script:

1. reads `.env` from the repository root,
2. verifies `SUPABASE_URL`, `SUPABASE_ANON_KEY` and `RAZORPAY_KEY_ID` are present
   and non-empty, and **exits non-zero** if any are missing,
3. runs `flutter build web --release` with those three values passed as
   `--dart-define` (plus `MAPBOX_ACCESS_TOKEN`),
4. prints a sanity check confirming the values appear in `main.dart.js`.

### Publishing the result

Copy the build over the root, keeping `.env` and the static pages intact:

```powershell
Copy-Item -Path build\web\* -Destination . -Recurse -Force -Exclude .last_build_id
```

Then commit the changed root files — they are the deployed site. Skipping the
copy is the most common reason a "successful" build does not change the live
site.

---

## Why plain `flutter build web` breaks the site

`pubspec.yaml` declares `.env` as a bundled asset, so a normal build inlines the
config. On Hostinger that asset is served with **HTTP 403**, so the client
resolves an empty Supabase URL, throws during start-up, and the visitor gets a
**blank white screen**.

`lib/config/supabase_config.dart` therefore resolves in this order:

```
--dart-define  ->  .env asset  ->  empty string
```

- **Web** gets its values from `--dart-define` (baked in by `tool/build_web.ps1`).
  `lib/main.dart` skips `dotenv.load()` entirely when `kIsWeb` is true.
- **Mobile** loads the `.env` asset via `flutter_dotenv`, because the platform
  asset bundle is not subject to the host's 403 rule.

If the live site starts showing a white screen, the build was almost certainly
made without `tool/build_web.ps1`.

---

## Root-level files that must stay tracked

`.gitignore` lists generated `assets/` subfolders but must not ignore any of the
following, because the deployed site needs them:

| Path | Why |
| --- | --- |
| `index.html` | Landing page / SEO shell |
| `main.dart.js` | The compiled app |
| `flutter.js`, `flutter_bootstrap.js`, `flutter_service_worker.js` | Flutter loader + update service worker |
| `canvaskit/` | Web renderer (also `skwasm` variants) |
| `manifest.json`, `favicon.png`, `icons/` | PWA install metadata |
| `version.json` | Service-worker version handshake |
| `robots.txt`, `sitemap.xml` | Crawler directives |
| `.htaccess` | MIME types, compression, cache policy, redirects |
| `privacy-policy/`, `delete-account/` | Static legal pages |
| `logo.png` | Referenced by the legal-page footers |

Generated `assets/` subfolders (`AssetManifest.bin`, `packages/`, `shaders/`,
`fonts/`) *are* ignored — they are rebuilt by Flutter.

> `web/` holds the **source** of `index.html`, `manifest.json`, `robots.txt`,
> `sitemap.xml`, `icons/` and `favicon.png`. The root holds the **deployed
> copies**. If you edit a web shell file, edit it in `web/` *and* re-copy it to
> the root, otherwise the next build silently reverts your change. A build will
> overwrite the root copy from `build/web/`, so the source of truth for the
> shell is `web/`.

---

## Static legal pages

`privacy-policy/` and `delete-account/` are hand-written HTML outside the Flutter
app, so they are crawlable and readable without a JS runtime — which is what
Google Play and the Razorpay onboarding review require.

### `privacy-policy/` used to be `privacy-policy-2/`

The folder originally shipped with a leftover `-2` suffix from a duplicate
upload. It is now `privacy-policy/`, and the old path is preserved with a
**301 permanent redirect** so existing links and search rankings survive:

- Apache (production) — `.htaccess`, `RedirectMatch 301`
- Node preview server — `server.js`, explicit `res.writeHead(301, ...)`

Both handle the trailing-slash variant. If you reintroduce a rename here, add
the redirect in **both** files.

These paths are also referenced from:

- `sitemap.xml` and `web/sitemap.xml`
- the footers of both legal pages
- `lib/features/profile/screens/privacy_policy_screen.dart` (`openWebsite`)
- `lib/features/profile/screens/delete_account_screen.dart` (`openWebsite`)

---

## SEO shell

The Flutter web build is a JS bundle, so `index.html` carries the crawlable
content: title, description, canonical URL, Open Graph and Twitter tags, and
JSON-LD. The Dart side injects per-screen tags at runtime through
`lib/core/utils/seo_tags*.dart` (`seo_tags_web.dart` for the browser,
`seo_tags_io.dart` as the no-op fallback).

Changing SEO metadata therefore means editing **two** places: `web/index.html`
for the static shell, and `lib/core/utils/seo_tags_web.dart` for the
per-screen tags.

`.htaccess` handles the caching split:

- `index.html`, `flutter_bootstrap.js`, `flutter_service_worker.js`,
  `version.json`, `main.dart.js` → `no-cache, no-store, must-revalidate`
- images, wasm, js → long-lived expiry (they are content-hashed or versioned)

Never put a long-lived cache header on the app shell; users will keep loading a
stale bundle after a release.

---

## Android

```bash
flutter build appbundle --release     # Play Store
flutter build apk --release           # sideload / QA
```

Signing reads `android/key.properties`, which is **git-ignored**. It must exist
locally with `storeFile`, `storePassword`, `keyAlias` and `keyPassword`.

`android/app/google-services.json` and `android/app/upload-keystore.jks` are
git-ignored for the same reason.

The app also enforces a minimum version from the `app_updates` table; see
`lib/core/services/` and `lib/app/widgets/force_update_gate.dart`. Bump the
version in `pubspec.yaml` and add a matching `app_updates` row when a release
must be forced on users.

---

## iOS

```bash
flutter build ipa --release
```

`ios/Runner/GoogleService-Info.plist` is git-ignored. Build from macOS with
Xcode signing configured. Push notifications require the APNs key uploaded to
the Firebase project.

---

## Database migrations

Migrations are **plain numbered SQL** applied in order; there is no migration
runner in this project. Apply them from the Supabase SQL editor, or with the
Supabase CLI:

```bash
supabase db push          # or paste each file into the SQL editor, in order
```

Rules:

- **Never edit a migration that has already been applied.** Add a new numbered
  file instead.
- Each file should be independently re-runnable (`IF NOT EXISTS`,
  `DROP POLICY IF EXISTS` first) so a partial failure can be retried.
- Schema changes ship in the same PR as the code that needs them. A PR that
  changes a table without its migration is not deployable.

`supabase/README.md` documents the folder layout, seed order, the read-only
`diagnostics/` probes and the `rollback/` scripts.

---

## Edge Function secrets

The seven Edge Functions in `supabase/functions/` need secrets that must never
be committed. Set them as Supabase Edge Function secrets:

| Secret | Used by |
| --- | --- |
| `SUPABASE_URL` | all functions |
| `SUPABASE_ANON_KEY` | all functions (client-facing calls) |
| `SUPABASE_SERVICE_ROLE_KEY` | all functions — **bypasses RLS** |
| `RAZORPAY_KEY_SECRET` | `razorpay-create-order`, `razorpay-verify`, `grocery-create-order`, `grocery-verify` |
| `FCM_SERVICE_ACCOUNT` | `send-notification`, `auto-push-notifications`, `order-push-notify` |

The Razorpay **key id** (`RAZORPAY_KEY_ID`) is publishable and lives in `.env`;
the **key secret** is server-only and lives here. The FCM service account is a
JSON blob — supply the whole file as the secret value.

Deploy with:

```bash
supabase functions deploy <function-name>
```

---

## Maps and location (Mapbox)

The map picker, listing/store pins and "Get directions" use Mapbox raster tiles
and geocoding. The client ships a **public** Mapbox token via the
`MAPBOX_ACCESS_TOKEN` `--dart-define` (see `tool/build_web.ps1`), read through
`lib/config/mapbox_config.dart`.

A public token is not a secret, but it **must be URL-restricted** so a copy
cannot be used against your quota:

1. In the Mapbox account open **Tokens → the OneDistrict token → Edit**.
2. Under **URL restrictions** allow only the production origin
   `https://onedistrict.in/*` (add any staging/preview origin you use).
3. Keep only the public scopes the app needs: `styles:tiles` and `fonts:read`
   (geocoding uses a public scope; never enable write scopes).
4. Save. Requests from any other origin are rejected.

If the map shows "Map unavailable", either the token was empty at build time
(rebuild with `tool/build_web.ps1` with `MAPBOX_ACCESS_TOKEN` set) or the origin
is not in the allow-list.

### Backfilling old listings

Listings created before `033_listings_geolocation.sql` have no coordinates and
show an address-based "Get directions" button (`MapLinks.openDirectionsTo`).
To upgrade them to precise pins, run the optional one-off geocoder. It needs a
**service-role key**, which must never be committed:

```powershell
$env:SUPABASE_URL="https://<ref>.supabase.co"
$env:SUPABASE_SERVICE_ROLE_KEY="<service-role-key>"
$env:MAPBOX_ACCESS_TOKEN="<token>"
dart run tool/backfill_listing_coordinates.dart          # add DRY_RUN=1 to preview
```

---

## Post-deploy checklist

```bash
flutter analyze                     # no new issues
flutter test
pwsh tool/build_web.ps1             # web only
Copy-Item build\web\* . -Recurse -Force -Exclude .last_build_id
```

Then confirm on the live site:

- [ ] The app boots — **not** a white screen.
- [ ] A category browse loads listings (proves Supabase config resolved).
- [ ] A grocery checkout reaches the Razorpay screen (proves the key id baked).
- [ ] `https://onedistrict.in/privacy-policy/` loads and
      `https://onedistrict.in/privacy-policy-2/` **301s** to it.
- [ ] `https://onedistrict.in/delete-account/` loads.
- [ ] `robots.txt` and `sitemap.xml` are served as text, not downloaded.
- [ ] Hard-refresh: the service worker picks up the new `version.json`.
