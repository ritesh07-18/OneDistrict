# Changelog

All notable changes to OneDistrict are recorded here.

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and
this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).
The app version lives in `pubspec.yaml` (`version:`) and is mirrored to
`version.json` at the repository root for the Flutter service worker.

---

## [Unreleased]

### Changed
- **Repository reorganised for maintainability** (no functional change):
  - All 46 root-level SQL scripts moved into `supabase/migrations/`,
    `supabase/seeds/`, `supabase/diagnostics/`, `supabase/rollback/` and
    `supabase/superseded/`, numbered in apply order.
  - `lib/core/services/` slimmed to genuinely cross-cutting services; the
    feature-specific ones moved into the feature that owns them.
  - Every non-`events` feature now separates `screens/`, `widgets/`, `models/`,
    `services/`, `providers/`, `utils/` and `constants/`.
  - `lib/main.dart` reduced to bootstrap only; the app shell moved to
    `lib/app/`.
  - All intra-project imports converted to absolute `package:onedistrict/…`.
  - Added `README.md`, `CONTRIBUTING.md`, `CHANGELOG.md` and `docs/`.

### Security
- `assets/.env` — a committed file containing real Supabase and Razorpay
  values — removed from version control and from disk. **These values should be
  considered exposed and rotated.**
- `.gitignore` no longer ignores `.env.example`; it now ignores `.env.*`,
  service-account files, keystores and private keys.
- Added `intl` as a direct dependency (it was used in three files but only
  resolved transitively).

---

## [1.0.5]

### Added
- Online payment (Razorpay UPI) for event bookings, gateway-only.
- Login gate (`popOnSuccess`) on admin surfaces.
- Admin ticket-type edit sheet.
- Friendly time-of-day greeting on the dashboard header.
- Navratri Dandiya/Garba SEO keywords, `robots.txt` and `sitemap.xml`.

### Changed
- Force update to `1.0.5` via `min_version` + `force_update`.
- Web banner tap opens the events browse screen.
- Ticket bottom-sheet overflow fixed.
- Errors surfaced to users as generic, friendly messages instead of raw
  Postgres/auth errors.

---

## [1.0.4]

### Changed
- Grocery ordering held on hold pending a payment audit.
- Web banner tap opens events browse.
- Ticket prices and store minimum order applied.
- Fixed infinite RLS recursion on the `grocery_shops` policy.
- Rebuilt the web bundle.

---

## [1.0.3]

### Added
- Razorpay UPI checkout for grocery ordering (card option removed).
- `grocery-create-order` and `grocery-verify` Edge Functions.
- Google-Flavoured online payment ordering: create a Razorpay order after
  placing the grocery order, verify the signature, then mark the order paid.
- `LSApplicationQueriesSchemes` for iOS Razorpay UPI.

### Changed
- Grocery notification texts cleaned up; ordering gated behind payment.

---

## [1.0.2]

### Added
- Razorpay payment gateway for event bookings.
- Events browse screen so banner taps land somewhere useful.
- iOS `LSApplicationQueriesSchemes` for Razorpay.

### Fixed
- Store action flow: `start_preparing` now shown after accepting an order.

---

## [1.0.1]

### Added
- Listing expiry and renewal (30-day extension, bulk admin renew, expiry
  notifications).
- Contact analytics.
- Admin password reset RPC.

---

## [1.0.0]

### Added
- Initial public release: district business directory (properties, vehicles,
  businesses, services) with categories, search, images, reviews and ratings.
- Grocery ordering: storefront, catalogue, cart, checkout, order lifecycle and
  delivery tracking.
- Store-owner console for catalogue and order management.
- Events and ticketing: browse, ticket types, digital QR tickets, admin
  scanner and reports.
- Authentication: phone-number sign-in, sign-up, forgot password.
- Home banners, home-section configuration and featured listings.
- Admin console: listing approval, banner manager, notification centre,
  analytics, reviews, suggestions, vendors/stores, image recompression.
- English and Hindi interface.
- Push notifications via Firebase Cloud Messaging with a scheduled local
  fallback.
- Account deletion and privacy policy pages.
