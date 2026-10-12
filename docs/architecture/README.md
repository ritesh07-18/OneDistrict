# Architecture

This document describes how OneDistrict is actually built today. It documents
what exists — not an aspiration.

- [The 10-second version](#the-10-second-version)
- [Runtime topology](#runtime-topology)
- [Frontend architecture](#frontend-architecture)
- [The three layers](#the-three-layers)
- [Data flow](#data-flow)
- [Authentication flow](#authentication-flow)
- [Authorization model](#authorization-model)
- [Payments flow](#payments-flow)
- [Notifications](#notifications)
- [Caching](#caching)
- [Internationalisation](#internationalisation)
- [Platform differences](#platform-differences)
- [Known architectural debt](#known-architectural-debt)

---

## The 10-second version

One Flutter codebase compiles to three targets (Android, iOS, web). There is no
custom server: Supabase provides Postgres, Auth, Storage, Realtime and Edge
Functions. The Flutter client talks to Supabase directly over PostgREST and
WebSocket, constrained by Row Level Security. Anything that must be trusted —
placing an order, advancing its status, verifying a payment — is a Postgres
function, not client code.

---

## Runtime topology

```mermaid
flowchart TB
    subgraph Clients["Clients"]
        A["Android / iOS<br/>(Flutter)"]
        W["Web<br/>(Flutter, Hostinger)"]
    end

    subgraph Edge["Supabase Edge Functions (Deno)"]
        F1["razorpay-create-order"]
        F2["razorpay-verify"]
        F3["grocery-create-order"]
        F4["grocery-verify"]
        F5["send-notification"]
        F6["order-push-notify"]
        F7["auto-push-notifications"]
    end

    subgraph Supabase["Supabase"]
        AUTH["GoTrue Auth"]
        PG[("PostgreSQL 17<br/>+ RLS + RPCs")]
        RT["Realtime (WebSocket)"]
        ST[("Storage buckets")]
    end

    subgraph External["External services"]
        RZ["Razorpay"]
        FCM["Firebase Cloud Messaging"]
    end

    A -->|"PostgREST / HTTPS"| AUTH
    A -->|"PostgREST / HTTPS"| PG
    A <-->|"Realtime"| RT
    A -->|"upload"| ST
    A -->|"checkout (UPI / card)"| RZ
    W -->|"PostgREST / HTTPS"| PG
    W <-->|"Realtime"| RT
    W --> ST

    PG -->|"pg_net"| F6
    PG -->|"pg_cron"| F7
    F1 <--> RZ
    F2 <--> RZ
    F3 <--> RZ
    F4 <--> RZ
    F5 --> FCM
    F6 --> FCM
    F7 --> FCM
    FCM --> A
```

**There is no application server.** Edge Functions exist only where a secret is
required (Razorpay key secret, service-role key, FCM credentials) or where a
database trigger needs an HTTP call (`pg_net`).

---

## Frontend architecture

### Single entry point

`lib/main.dart` does start-up sequencing and nothing else:

1. Load configuration — `.env` asset on mobile, `--dart-define` on web.
2. `Supabase.initialize(url, anonKey)`.
3. Hand the navigator key to `FCMService` so a push tap can route.
4. `runApp(AppProviders(child: OneDistrictApp()))`.
5. Defer Firebase/FCM + local-notification scheduling to
   `addPostFrameCallback` so the splash paints immediately.

Everything else is under `lib/app/`:

| File | Role |
| --- | --- |
| `app/app.dart` | `OneDistrictApp` (the `MaterialApp`: theme, locale, delegates) and `AppProviders` (the `MultiProvider` tree) |
| `app/app_navigator.dart` | The single `GlobalKey<NavigatorState>` |
| `app/widgets/force_update_gate.dart` | Polls `UpdateService` on mount and on every `AppLifecycleState.resumed`; stacks `ForceUpdateScreen` as an overlay so the session is never torn down |
| `app/widgets/notification_listener.dart` | Ties realtime notification subscriptions to the Supabase auth session lifecycle |

### State management

`provider` with `ChangeNotifier`. Three providers are registered at the root:

| Provider | Purpose |
| --- | --- |
| `LanguageProvider` | Current `Locale`; resolves `tr()` / `trWith()` against `l10n/translations.dart` |
| `AuthProvider` | Read-only mirror of `Supabase.instance.client.auth.currentUser` |
| `GroceryCartProvider` | In-memory cart, keyed by product id |

Anything feature-scoped belongs to that feature (`features/grocery/providers/`).

### Navigation

Navigation is **imperative** — there is no router, no named-route table and no
`onGenerateRoute`. Screens push each other directly:

```dart
Navigator.push(
  context,
  MaterialPageRoute(builder: (_) => const ListingDetailsScreen(listing: listing)),
);
```

`SplashScreen` is the app's single root route and `pushReplacement`s to
`HomeScreen` after a short delay. The app is **browse-first**: unauthenticated
users can read almost everything, and actions that need an account call
`requireLogin()` from `features/auth/utils/auth_gate.dart`, which shows a dialog
and pushes `LoginScreen` / `SignupScreen`.

### Responsive strategy

There is no global width clamp. `core/widgets/responsive_content.dart`
(`ResponsiveLayout` / `ResponsiveContent`) adapts content per screen, and
`HomeScreen` renders a desktop side-rail shell on wide viewports while phones
keep the exact mobile layout. `AppBackground` supplies the app-wide gradient and
watermark.

---

## The three layers

```mermaid
flowchart TB
    subgraph app["lib/app — app shell"]
        A1["OneDistrictApp"]
        A2["ForceUpdateGate"]
        A3["NotificationListener"]
    end
    subgraph feat["lib/features — product features"]
        F1["grocery"]
        F2["events"]
        F3["listings"]
        F4["auth"]
        F5["admin"]
        F6["..."]
    end
    subgraph core["lib/core — shared building blocks"]
        C1["services (FCM, notifications, updates, images)"]
        C2["cache"]
        C3["theme"]
        C4["utils"]
        C5["widgets"]
        C6["constants / models"]
    end
    subgraph cfg["lib/config + lib/l10n"]
        X1["supabase_config"]
        X2["translations"]
    end

    app --> feat
    app --> core
    app --> cfg
    feat --> core
    feat --> cfg
    core --> cfg
```

**Dependency rule:** `core` sits below `features` and must never import from
`features`. A `core` file that needs a screen belongs in `features/`.

This rule is currently violated in a small number of places (mostly the
notification and auto-notification services, which deep-link into screens). Those
are listed under [known debt](#known-architectural-debt).

---

## Data flow

### A read (listings by category)

```mermaid
sequenceDiagram
    participant U as User
    participant S as Screen
    participant SV as Service
    participant C as CacheService
    participant P as PostgREST
    participant DB as Postgres + RLS

    U->>S: opens "Sweet Shop" category
    S->>SV: getListings(category)
    SV->>C: get("listings:Sweet Shop")
    alt cache hit
        C-->>SV: rows
    else cache miss
        SV->>P: select … or(category.eq, title.ilike)
        P->>DB: query as role `authenticated`
        DB-->>P: RLS-filtered rows
        P-->>SV: rows
        SV->>C: set(key, rows, ttl: 30m)
    end
    SV-->>S: List<Map<String, dynamic>>
    S-->>U: grid of cards
```

Writes that belong to a user go through the same path, but any operation that
must be trustworthy (place order, advance order status, renew a listing, review
items) is a **Postgres RPC** so the rules are enforced server-side.

### A grocery order (the most important flow)

```mermaid
sequenceDiagram
    participant C as Customer
    participant App as Flutter
    participant DB as Postgres RPC
    participant EF as grocery-create-order
    participant RZ as Razorpay
    participant GV as grocery-verify
    participant ST as Store owner app

    C->>App: Checkout
    App->>DB: grocery_place_order(cart, address, payment_method)
    Note over DB: validates stock, minimum order value,<br/>writes order + items + history<br/>status = AWAITING_PAYMENT
    DB-->>App: order_no
    App->>EF: POST /grocery-create-order { order_no }
    EF->>DB: read grocery_orders.total (service role)
    EF->>RZ: create order (amount from DB, never the client)
    EF->>DB: stamp gateway_order_id
    EF-->>App: gateway order id
    App->>RZ: open checkout (UPI)
    RZ-->>App: payment result
    App->>GV: POST /grocery-verify { order_id, payment_id, signature }
    GV->>GV: HMAC-SHA256(order_id|payment_id) == signature
    GV->>DB: grocery_confirm_online_payment(...)
    Note over DB: status = PENDING_STORE_APPROVAL,<br/>payment_status = paid
    ST->>App: realtime grocery_orders event
    ST->>DB: grocery_advance_status(...)
```

The amount sent to Razorpay is read from the database by the Edge Function, not
taken from the client, so a tampered cart total cannot change what is charged.

### Realtime notifications

`NotificationService` (`core/services/`) subscribes to two Postgres changes
feeds and converts rows into snackbars with a tap-through:

| Channel | Table | Behaviour |
| --- | --- | --- |
| `notifications-channel` | `notifications` | Generic in-app message; taps open the related listing or order |
| grocery channel | `grocery_orders` | New-order alert for store owners; status-change alert for customers |

Both are started and stopped by `NotificationListenerWrapper` according to the
auth session, so a signed-out user receives nothing.

---

## Authentication flow

The product is phone-first, but Supabase Auth is email-first. The app bridges
the two by constructing a **synthetic email** from the phone number:

```mermaid
flowchart LR
    A["User types<br/>+91 98765 43210"] --> B["normalise to digits<br/>9876543210"]
    B --> C["'9876543210@onedistrict.app'"]
    C --> D["Supabase Auth<br/>signInWithPassword"]
    D -->|success| E["AuthProvider.user set<br/>→ realtime subscriptions start"]
    D -->|failure| F["generic error text<br/>(no raw auth error leaked)"]
```

- Domain constant: `kAuthEmailDomain` in `core/constants/app_constants.dart`.
- Screens: `features/auth/screens/{login,signup,forgot_password}_screen.dart`.
- Session state: `features/auth/providers/auth_provider.dart`.
- Lazy gate: `features/auth/utils/auth_gate.dart` → `requireLogin(context)`.
- Admin password reset: `admin_reset_password(email, new_password)` RPC, called
  from `features/admin/screens/reset_password_admin_screen.dart`.

The session is persisted by `supabase_flutter` (local storage on web, secure
storage on mobile), so the app resumes signed in.

---

## Authorization model

Authorization is **database-controlled**. The client never asserts a role.

```mermaid
flowchart TB
    A["Request with the anon key<br/>(role = anon) or the user JWT<br/>(role = authenticated)"] --> B{"Postgres RLS<br/>policy on the table"}
    B -->|allows| C["Rows returned"]
    B -->|"needs admin"| D{"public.is_admin()"}
    D --> E{"public.profiles.role = 'admin'<br/>for auth.uid()"}
    E -->|yes| C
    E -->|no| F["0 rows / error"]
```

Key points:

- `public.profiles.role` is **not writable by the client**. Grants are
  column-level and `role` is deliberately absent, so a user cannot `PATCH` their
  own row to `admin`. See `supabase/migrations/030_security_advisor_fix.sql`.
- `public.is_admin()` is `SECURITY DEFINER` with an empty `search_path` and a
  fully schema-qualified body.
- RLS policies must not trust `auth.jwt() -> 'user_metadata'` — that is
  user-writable. `supabase/migrations/030_security_advisor_fix.sql` removed those
  branches.
- Views are `security_invoker = true` so they inherit the underlying RLS instead
  of running as their (superuser) owner.
- `public.v_grocery_orders` previously joined `auth.users` to expose a display
  name; it now reads `public.profiles` so no customer PII is reachable from an
  unauthenticated query.

> The migrations shipped in this repository predate
> `public.profiles` / `public.is_admin()`, which were created outside the repo.
> A from-scratch rebuild against an empty database is not currently possible —
> see [known debt](#known-architectural-debt).

---

## Payments flow

Two payment flows, one shape. Razorpay is the only gateway.

| | Event tickets | Grocery orders |
| --- | --- | --- |
| Create order | `razorpay-create-order` | `grocery-create-order` |
| Verify | `razorpay-verify` → `event_gateway_confirm` | `grocery-verify` → `grocery_confirm_online_payment` |
| Client service | `features/events/services/razorpay_service.dart` | (reuses the events service) |
| Guard | `event_payment_settings.gateway_enabled` and `gateway_provider = 'razorpay'` | minimum order value, stock, `AWAITING_PAYMENT` gate |

Both verify an HMAC-SHA256 signature of `order_id|payment_id` against
`RAZORPAY_KEY_SECRET`, which exists only as an Edge Function secret. The client
sends the key **id** (publishable); it never sees the secret.

Grocery also supports cash on delivery, which skips the gateway entirely and
goes straight to `PENDING_STORE_APPROVAL`.

---

## Notifications

Three mechanisms, all optional:

1. **Push (FCM)** — `FCMService` registers the device token in
   `device_tokens` and handles taps. Native only; the web build has no Firebase
   web config.
2. **Edge Function push** — `send-notification` (admin broadcast, bearer-token
   + admin checked), `order-push-notify` (targeted, invoked from the database
   via `pg_net`) and `auto-push-notifications` (a `pg_cron` job that picks a
   random message from `notification_pool` and broadcasts it).
3. **Local scheduled** — `AutoNotificationService.scheduleDaily()` schedules a
   daily local notification as a fallback. It respects the current language via
   `LanguageProvider.lastLocaleCode`.

In-app delivery for messages that arrive while the app is open is handled by
`core/services/notification_service.dart` (Realtime → snackbar).

---

## Caching

`core/cache/cache_service.dart` is a process-lifetime `Map<String, List<dynamic>>`
with a 30-minute default TTL and three operations: `get` / `set` /
`invalidate` / `invalidateByPrefix` / `invalidateAll`.

It is used by the listing, category, search, home, admin and property screens to
avoid re-querying Supabase on every navigation. Writes that change cached data
call `invalidateByPrefix` so the next read refetches.

**Limitation:** it only stores `List<dynamic>`, so single-row queries cannot be
cached. It is also not shared between isolates and does not survive a restart.

---

## Internationalisation

- Strings: `lib/l10n/translations.dart` — two top-level `const` maps,
  `translations` (636 keys × `en`/`hi`) and `categoryTranslations`
  (49 keys × `en`/`hi`).
- Runtime: `LanguageProvider` exposes `locale`, `isHindi`, `tr(key)`,
  `trWith(key, values)` and `trCategory(name)`. The toggle is binary
  (English ↔ Hindi) and is not persisted — it resets to English on each launch.
- `MaterialApp.supportedLocales` is hardcoded to `[en, hi]` in
  `lib/app/app.dart`; adding a language means editing both files.
- A missing key falls back to rendering the raw key, so an incomplete
  translation shows up as a visible identifier rather than a crash.

---

## Platform differences

| Concern | Web | Mobile |
| --- | --- | --- |
| Config source | `--dart-define` (Hostinger returns 403 for the bundled `.env` asset) | `.env` asset via `flutter_dotenv` |
| Firebase / FCM | skipped entirely | initialised after the first frame |
| Force update gate | skipped (web always gets the latest deploy) | active, checks `app_updates` on resume |
| SEO tags | `core/utils/seo_tags_web.dart` mutates the document | `seo_tags_io.dart` no-op |
| Ticket sharing | `ticket_transfer_web.dart` (XFile + share) | `ticket_transfer_io.dart` (temp file + `share_plus` + `gal`) |
| Desktop shells | `linux/`, `macos/`, `windows/` runners exist but are not a supported target | — |

---

## Known architectural debt

Documented, not fixed, so the next engineer knows what they are looking at.

### 1. `core` imports `features` in a few places

| File | Imports |
| --- | --- |
| `core/services/notification_service.dart` | grocery order status, order tracking, listing details |
| `core/services/fcm_service.dart` | order tracking, listing details |
| `core/services/auto_notification_service.dart` | grocery home, events browse (for deep links) |
| `features/auth/utils/auth_gate.dart` | login and signup screens |

This inverts the layering and is the root cause of every import cycle. The fix
is a route-name table or an injectable navigator callback, so `auth_gate` can
navigate without importing a concrete widget.

### 2. Circular imports

The significant cycles are:

- `home_screen` ⇄ `profile_screen` (each pushes the other)
- `grocery_storefront` → `my_orders` → `order_tracking` → `edit_order` →
  `grocery_storefront` (the product picker lives inside the storefront)
- `login_screen` ⇄ `signup_screen`

Dart allows cycles, but they force coupled compilation and block isolated
testing.

### 3. Five near-identical listing-browse screens

`features/search`, `features/services`, `features/vehicles`,
`features/properties` and `features/businesses` are 73% identical; they differ
only in the category they pass in. Collapsing them into one
`ListingsByCategoryScreen(category)` would remove roughly a thousand lines.

### 4. Duplicate logic

- The admin check (`userMetadata['is_admin'] == true || email == kAdminEmail`)
  is implemented in four services. Extract to one `admin_guard.dart`.
- Order rules (`canCancel` / `canEdit` / `needsReview`) exist both as getters on
  `GroceryOrder` and as statics on `GroceryOrderStatus`; they can disagree.
- `image_deduplication_service` and `image_recompress_service` both talk to the
  `listings` bucket with the same sha256 scheme but never call each other.

### 5. Multi-class files

`home_screen.dart` (2 classes), `grocery_storefront_screen.dart` (3),
`grocery_owner_orders_screen.dart` (4), `grocery_models.dart` (11 classes plus
two free functions). Splitting them would make grep-by-class-name work.

### 6. No automated coverage

`test/widget_test.dart` is a placeholder that asserts `true`. Any refactor of
the order lifecycle or payment flow is currently unverified by CI.

### 7. Database has no migration runner

Migrations are applied by hand, in order, via the Supabase SQL Editor or
`supabase db query`. Nothing detects a skipped or mis-ordered migration. See
`supabase/README.md` for the order that correctness depends on.
