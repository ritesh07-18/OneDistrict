# OneDistrict — Product Requirements Document

**Status:** As-built specification (v1.0.5)
**Purpose:** Complete, self-contained specification of the OneDistrict product and
implementation as it exists today. Sufficient to rebuild the product from an empty
repository by a team that has never seen the codebase.
**Source of truth:** `lib/`, `supabase/`, `web/`, `android/`, `ios/`

> **How to use this document.** Sections 1–9 are product scope: what the app is,
> who it serves, and what every feature must do. Sections 10–19 are the build
> specification: data model, RPCs, Edge Functions, security, design system,
> architecture conventions and the deploy runbook. Section 20 lists known gaps so
> a rebuilding team does not accidentally "reproduce" defects as if they were
> requirements.

---

## Table of contents

1. [Executive summary](#1-executive-summary)
2. [Product vision, goals and non-goals](#2-product-vision-goals-and-non-goals)
3. [Users, personas and roles](#3-users-personas-and-roles)
4. [Platforms and technology stack](#4-platforms-and-technology-stack)
5. [Information architecture and navigation](#5-information-architecture-and-navigation)
6. [Feature specification](#6-feature-specification)
7. [Cross-cutting behaviour](#7-cross-cutting-behaviour)
8. [Design system](#8-design-system)
9. [Localisation](#9-localisation)
10. [Database schema](#10-database-schema)
11. [RPC catalogue](#11-rpc-catalogue)
12. [Grocery order state machine](#12-grocery-order-state-machine)
13. [Events and ticketing state machines](#13-events-and-ticketing-state-machines)
14. [Edge Functions](#14-edge-functions)
15. [Security model](#15-security-model)
16. [Notifications](#16-notifications)
17. [Seed data](#17-seed-data)
18. [Build, deploy and operations runbook](#18-build-deploy-and-operations-runbook)
19. [Definition of done / acceptance criteria](#19-definition-of-done--acceptance-criteria)
20. [Known issues, gaps and backlog](#20-known-issues-gaps-and-backlog)
21. [Appendix — repository file inventory](#21-appendix--repository-file-inventory)

---

## 1. Executive summary

### 1.1 What OneDistrict is

OneDistrict is a **district-level super app** for a single Indian district
(currently Balrampur, Uttar Pradesh). It consolidates four previously fragmented
needs into one application:

1. **Local discovery** — a classifieds-style directory of properties, vehicles,
   businesses and services, browsable by category, with ratings, reviews and
   direct call/WhatsApp contact.
2. **Neighbourhood grocery ordering** — a multi-store catalogue, cart, checkout
   with online (Razorpay UPI) or cash-on-delivery payment, a full order lifecycle
   state machine shared between customer and store owner, live order tracking,
   item-level availability negotiation, and support tickets.
3. **Events and ticketing** — a data-driven ticketing engine. Admins publish
   events with multiple ticket tiers; customers book, pay through Razorpay, and
   receive a QR-coded digital ticket. Gate staff scan tickets with an in-app
   camera scanner backed by double-scan-safe redemption.
4. **Platform administration** — moderation of listings and reviews, banner and
   home-section management, analytics, broadcast and scheduled push
   notifications, store/vendor management, image recompression, community feature
   requests, and admin password reset.

The unifying idea: **one app, one login, one district.** Every module shares a
single Supabase identity, a single admin role, a single notification pipeline and
a single design system.

### 1.2 Current scale and shape

| Dimension | Value |
| --- | --- |
| App version | `1.0.5+5` (mirrored to `version.json` as `1.0.5` / build `5`) |
| Flutter | 3.44.x, Dart SDK `^3.12.0` |
| Dart source | 131 files in `lib/`, ~25,700 lines |
| Database migrations | 31 numbered SQL files, applied in strict order |
| Edge Functions | 7 |
| Seed scripts | 4 groups (categories, event, 7-file grocery price list) |
| Locales | English (primary) + Hindi |
| Platforms shipped | Android, iOS, Web (PWA) |
| Platforms scaffolded but unsupported | Linux, macOS, Windows desktop runners |
| Admin identity | One hardcoded email `7398500509@onedistrict.app` + `public.profiles.role = 'admin'` |
| Payment provider | Razorpay (UPI / cards / netbanking), gateway-only |
| Push provider | Firebase Cloud Messaging v1 (direct HTTP, no Admin SDK) |
| Production web | `https://onedistrict.in` on Hostinger, served from the repository root |

### 1.3 Product principles

These principles are load-bearing. A change that violates one of them should be
rejected in review.

| # | Principle | Consequence |
| --- | --- | --- |
| P1 | **Browse-first, login-lazy** | A signed-out visitor can browse listings, categories, grocery catalogues and events, and read tickets/reviews. Login is requested at the moment of an action, not at launch. |
| P2 | **The database is the authority** | Anything that must be trusted — placing an order, advancing a status, confirming a payment — is a Postgres function. The client calls an RPC; it never writes the row directly. |
| P3 | **Money is never taken from the client** | Amounts are read from the booking/order row on the server. The client can suggest, never decide. |
| P4 | **No raw errors reach the user** | Every failure is funnelled through a generic, friendly message. Raw Postgres/Auth text is never displayed. |
| P5 | **Publishable values only in the client** | The client ships `SUPABASE_ANON_KEY` and `RAZORPAY_KEY_ID`. Service-role key, Razorpay key secret and the FCM service account exist only as Edge Function secrets. |
| P6 | **Configuration is data, not code** | Banners, home sections, notification copy, store hours, min order values, ticket types and event payment settings are all rows an admin can change without a release. |
| P7 | **Bilingual by construction** | Every user-facing string exists in English and Hindi from the day it is written. |
| P8 | **Admin is a database fact** | Admin privilege is `public.profiles.role = 'admin'`, readable only with `service_role`. A client cannot grant itself admin. |

---

## 2. Product vision, goals and non-goals

### 2.1 Vision

> Become the default digital front door for a district: the place a resident goes
> to find a shop, book a vendor, order groceries and get a ticket — without
> needing to know which local business operates which app.

### 2.2 Goals

| ID | Goal | Success signal |
| --- | --- | --- |
| G1 | Consolidate district commerce into one installable app | One login covers listings, grocery and events |
| G2 | Make local discovery usable on a low-end phone and a slow connection | Images compressed to JPEG q50 / min 800px; content-hash dedup; 30-minute in-memory cache; 636-key bilingual string table |
| G3 | Make contact frictionless | One-tap Call and WhatsApp on every listing, with click-through analytics |
| G4 | Give stores a real order-management tool, not a spreadsheet | Full accept→prepare→pack→dispatch→deliver lifecycle with customer-visible tracking |
| G5 | Give event organisers a sell-through tool with a real gate | Ticket inventory with atomic reservation, QR tickets, camera scanning, scan audit log |
| G6 | Take payments without a server | Razorpay checkout in-app, HMAC-verified server-side, no self-confirming client |
| G7 | Give the operator total control without a redeploy | Admin hub covering moderation, banners, home sections, push, vendors, analytics |
| G8 | Survive store review and payment-gateway onboarding | Static crawlable legal pages, privacy policy, account deletion, force-update mechanism |

### 2.3 Non-goals (explicitly out of scope as of v1.0.5)

- **Native desktop apps.** `linux/`, `macos/`, `windows/` runners exist from
  `flutter create` but are unsupported. The responsive web build is the desktop
  experience.
- **Multi-district tenancy.** The district is a deployment-time constant, not a
  runtime setting. `district` exists as a column on listings and profiles but is
  not used for partitioning.
- **A marketplace with third-party sellers.** Grocery stores are first-party
  vendors whose `store_owner_id` points at an `auth.users` row.
- **Subscription plans.** `listings.plan_type` exists (`free` / `basic` /
  `premium`) as a payment-gate insertion point, but there is no paywall.
- **Chat / messaging between users.** There is a *contact* affordance (call,
  WhatsApp) and a support-ticket flow, but no in-app conversation.
- **Listing share / deep-linking.** Removed in commit `4d72908`. Web banner taps
  route to the events browse screen instead.
- **Multi-language beyond en/hi.**
- **Automated SLA timers.** No cron closes a stale order, no payment ever
  auto-fails, no delivery ever auto-fails. All transitions are event-driven.

---

## 3. Users, personas and roles

### 3.1 Roles

| Role | How identified | What they can do |
| --- | --- | --- |
| **Anonymous visitor** | `anon` Supabase role; `auth.uid() IS NULL` | Browse listings, categories, search, grocery catalogues, event listings, ticket types, reviews, public legal pages, banners, home sections, app-update config |
| **Registered resident** | `authenticated`; `public.profiles` row exists | Everything above, plus: add/edit/delete own listings, review listings, place and track grocery orders, book event tickets, upload shopping lists, raise support tickets, renew own listings, set language, delete account |
| **Store owner (vendor)** | `authenticated` + `grocery_shops.store_owner_id = auth.uid()` | Everything a resident can do, plus: manage own store profile and hours, manage own product catalogue and categories, receive and action orders for their store, review item availability, resolve support tickets, delete own shopping-list *reads* (no — deletion is admin-only, see §6.7) |
| **Administrator** | `public.profiles.role = 'admin'` via `public.is_admin()`, **or** JWT email `7398500509@onedistrict.app` via `public.event_is_admin()` | Everything, plus: moderate listings and reviews, manage banners, home sections, app updates, notification pool, grocery config, stores and vendor assignment, all events/bookings/tickets/scans, bulk renewals, expiry overrides, image recompression, admin password reset, view all analytics |
| **Service role** | `service_role` JWT; Edge Functions only | Bypasses RLS. Used by all 7 Edge Functions. Never in a client. |
| **System** | Internal `changed_by_role` value in audit trails | Emits auto-push notifications from `notification_pool` on a pg_cron schedule |

### 3.2 Personas

**P1 — Ramesh, 34, shop owner.** Wants a phone number and address that people can
find and call. Creates a listing for his electronics shop, wants it reviewed
quickly, wants calls tracked so he knows which listings are worth renewing.

**P2 — Sunita, 29, homemaker.** Orders 15–20 grocery items twice a week from the
store on her street. Cares about the selling price (not MRP), a minimum order
that is not a surprise, cash on delivery when the delivery boy is at the door, and
knowing exactly where her order is.

**P3 — Amit, 22, student.** Finds a Dandiya Night event on the home banner, buys
two tickets with UPI, screenshots the QR ticket, shows it at the gate.

**P4 — Kavita, 40, event organiser.** Publishes "AR presents Dandiya Night" with
two ticket tiers, watches sales in real time, scans tickets at the entrance on
her phone, checks the scan log when someone argues they already used theirs.

**P5 — The operator (developer).** Single admin. Publishes banners, curates home
sections, sends broadcast push on a festival, moderates listings, resets a
customer's password over the phone.

---

## 4. Platforms and technology stack

### 4.1 Client

| Concern | Choice | Version | Rationale |
| --- | --- | --- | --- |
| Framework | Flutter | 3.44.x / Dart `^3.12.0` | Single codebase → Android, iOS, Web |
| State management | `provider` + `ChangeNotifier` | `^6.1.2` | Only three global stores; no codegen, no build_runner |
| Backend client | `supabase_flutter` | `^2.12.4` | Auth, Postgres, Storage, Realtime from one SDK |
| Payments | `razorpay_flutter` | `^1.4.6` | In-app UPI/cards; iOS needs `LSApplicationQueriesSchemes` |
| Push | `firebase_core`, `firebase_messaging` | `^4.12.1`, `^16.4.3` | Android/iOS only; web is a deliberate no-op |
| Scheduled local notifications | `flutter_local_notifications`, `timezone` | `^22.2.0`, `^0.11.0` | Engagement without a server round trip |
| QR | `qr_flutter` | `^4.1.0` | Ticket rendering |
| QR scan | `mobile_scanner` | `^7.1.0` | Gate redemption |
| Images | `image_picker`, `flutter_image_compress`, `cached_network_image` | `^1.1.2`, `^2.3.0`, `^3.4.1` | Pick → compress → cache |
| Image dedup | `crypto` | `^3.0.6` | SHA-256 content-addressed upload |
| Fonts | `google_fonts` | `^8.2.1` | Display text only; no bundled font family |
| Intl / dates | `intl` | `^0.20.2` | Currency and month formatting |
| App version | `package_info_plus` | `^8.0.0` | Force-update comparison |
| Config | `flutter_dotenv` | `^5.2.1` | Mobile-only `.env` asset load |
| Links | `url_launcher` | `^6.3.0` | Play Store, `tel:`, web URLs |
| Calling | `flutter_phone_direct_caller` | `^2.2.1` | Native direct call; `tel:` on web |
| Share / save | `share_plus`, `gal`, `path_provider` | `^11.1.0`, `^2.3.2`, `^2.1.5` | Ticket download and share |
| Localisation SDK | `flutter_localizations` | sdk | Material/Cupertino widget localisation only |
| Lint | `flutter_lints` | `^6.0.0` | `flutter analyze` must be clean |
| Icons | `flutter_launcher_icons` | `^0.14.1` | `assets/icon/app_icon.png` |

### 4.2 Backend

| Concern | Choice |
| --- | --- |
| Database | Supabase Postgres (target PG 17.6) |
| Auth | Supabase GoTrue, **email/password** with synthetic phone-derived addresses |
| Authorisation | Postgres Row Level Security + `SECURITY DEFINER` RPCs. No app-server auth layer. |
| API surface | PostgREST (tables, views) + `supabase-js` `.rpc()` |
| Object storage | Supabase Storage, 3 public buckets |
| Realtime | `notifications` and `grocery_orders` in the `supabase_realtime` publication, `REPLICA IDENTITY FULL` |
| Server-side compute | 7 Supabase Edge Functions (Deno) |
| Scheduled jobs | `pg_cron` → `pg_net` → `auto-push-notifications` |
| Extensions | `pg_trgm`, `pg_cron`, `pg_net`, `pgcrypto` |
| Migrations | Plain numbered `.sql`, applied in order. **No migration runner, no ORM.** |
| Rollback | Hand-written scripts in `supabase/rollback/` |

### 4.3 Hosting

| Target | Host | Notes |
| --- | --- | --- |
| Web | Hostinger, serving the **repository root** as the document root | Build output is committed at the root; `.gitignore` deliberately does not ignore it |
| Web config injection | `--dart-define` via `tool/build_web.ps1` | Plain `flutter build web` ships empty config → white screen |
| Android | Google Play | `flutter build appbundle --release` |
| iOS | App Store | `flutter build ipa --release` from macOS |
| Local web preview | `node server.js` on `:8080` | Convenience only; not production |

---

## 5. Information architecture and navigation

### 5.1 There are no named routes

The app has **no router**, no `routes:` table, no `onGenerateRoute`, no
`initialRoute` and no `pushNamed`/`goNamed` anywhere. Every transition is an
explicit `Navigator.push` / `pushReplacement` / `pushAndRemoveUntil` with a
`MaterialPageRoute` constructed at the call site.

`lib/app/app_navigator.dart` holds one `GlobalKey<NavigatorState>`
(`appNavigatorKey`) so context-free code — FCM notification taps, realtime
snackbar tap-through — can navigate.

**Requirement:** a rebuilding team must preserve this. Introducing a router is a
behavioural change, not a refactor, because deep-link and notification routing
are hand-rolled.

### 5.2 Launch sequence

```
main.dart
  WidgetsFlutterBinding.ensureInitialized()
  if (!kIsWeb) dotenv.load(fileName: '.env')     // web skips: Hostinger 403s the asset
  Supabase.initialize(url:, anonKey:)             // try/catch, logs and continues on failure
  FCMService.navigatorKey = appNavigatorKey
  runApp(AppProviders(child: OneDistrictApp()))
  addPostFrameCallback → _initFirebaseNotifications()   // deferred so splash paints first
                                                // returns early if kIsWeb
                                                // Firebase.initializeApp → FCMService.initialize
                                                // → AutoNotificationService.scheduleDaily
```

`OneDistrictApp` is wrapped in `Consumer<LanguageProvider>` so a language toggle
rebuilds the whole `MaterialApp`.

```
MaterialApp
  navigatorKey: appNavigatorKey
  title: 'OneDistrict'
  supportedLocales: [en, hi]  (hardcoded list)
  delegates: Global{Material,Widgets,Cupertino}Localizations + Default{Material,Cupertino}Localizations.delegate
  theme: appLightTheme()   darkTheme: appDarkTheme()   themeMode: ThemeMode.system
  builder: → ForceUpdateGate(child: AppBackground(child: …))
  home: NotificationListenerWrapper(child: SplashScreen())
```

### 5.3 Root navigation — `HomeScreen`

`HomeScreen` is the app shell, not a content page. It holds an `IndexedStack` of
5 tabs.

| Tab | Body | Gating | Mobile | Web ≥900px |
| --- | --- | --- | --- | --- |
| 0 | `DashboardScreen` | none | `BottomNavigationBar` | `_DesktopTopBar` + `NavigationRail` |
| 1 | `GroceryHomeScreen` | login-gated, **web only** (`if (kIsWeb)`) | hidden | tab present |
| 2 | `SearchScreen` | none | | |
| 3 | `AddListingScreen` | login-gated | | |
| 4 | `ProfileScreen` | login-gated | | |

- `PopScope` implements double-back-to-exit on Android.
- There is deliberately **no global width clamp** in `app.dart`. The desktop
  shell lives in `HomeScreen`; `ResponsiveContent` handles per-page containment.
- `SplashScreen` runs a 1200–1350 ms fade+scale animation of
  `assets/images/logo.png` (whitened with `ColorFiltered`) over a navy gradient
  `#0B1F4E` → `#07122E`, then `pushReplacement` to `HomeScreen`.

### 5.4 Complete screen inventory

#### Shell, auth and profile
| Screen | Path | Purpose |
| --- | --- | --- |
| `SplashScreen` | `features/splash/screens/splash_screen.dart` | Animated logo, then Home |
| `ForceUpdateScreen` | `features/update/screens/force_update_screen.dart` | Non-dismissable blocker; only exit is "Update Now" → Play Store |
| `HomeScreen` | `features/home/screens/home_screen.dart` | Tab shell + desktop chrome |
| `DashboardScreen` | same file | The actual home content |
| `LoginScreen` | `features/auth/screens/login_screen.dart` | Phone → synthetic email → `signInWithPassword`; `popOnSuccess` mode |
| `SignupScreen` | `features/auth/screens/signup_screen.dart` | Phone-first registration; name into `user_metadata` |
| `ForgotPasswordScreen` | `features/auth/screens/forgot_password_screen.dart` | Reset email for the synthetic address |
| `ProfileScreen` | `features/profile/screens/profile_screen.dart` | Account, Information, Language, Delete, Logout |
| `AboutScreen` | `features/profile/screens/about_screen.dart` | Story, version, feature list, credits |
| `PrivacyPolicyScreen` | `features/profile/screens/privacy_policy_screen.dart` | In-app policy + link to `/privacy-policy/` |
| `TermsScreen` | `features/profile/screens/terms_screen.dart` | In-app terms |
| `DeleteAccountScreen` | `features/profile/screens/delete_account_screen.dart` | Consequences + link to `/delete-account/` |

#### Home and discovery
| Screen | Path | Purpose |
| --- | --- | --- |
| `DashboardScreen` | `features/home/screens/home_screen.dart` | Banner carousel, greeting, dynamic home sections, category grid, Featured + Most Viewed carousels, suggestion card |
| `AllCategoriesScreen` | `features/categories/screens/all_categories_screen.dart` | Grid of all catalogue categories |
| `OtherCategoriesScreen` | `features/categories/screens/other_categories_screen.dart` | Overflow list |
| `CategoryListingsScreen` | `features/categories/screens/category_listings_screen.dart` | Generic cached listing grid for one category |
| `CategoryPickerScreen` | `features/categories/screens/category_picker_screen.dart` | Modal picker; returns a `CategoryItem` |
| `WeddingEventsScreen` | `features/categories/screens/wedding_events_screen.dart` | Sub-vendor hub for Wedding & Events |
| `PropertiesScreen` | `features/properties/screens/properties_screen.dart` | Listings where `type = 'Property'` |
| `VehiclesScreen` | `features/vehicles/screens/vehicles_screen.dart` | `type = 'Vehicle'` |
| `BusinessesScreen` | `features/businesses/screens/businesses_screen.dart` | `type = 'Business'` |
| `ServicesScreen` | `features/services/screens/services_screen.dart` | `type = 'Service'` |
| `SearchScreen` | `features/search/screens/search_screen.dart` | Debounced full-text search + paginated Load More |
| `SuggestionCenterScreen` | `features/suggestions/screens/suggestion_center_screen.dart` | Community feature requests, upvoting |

#### Listings
| Screen | Path | Purpose |
| --- | --- | --- |
| `AddListingScreen` | `features/add_listing/screens/add_listing_screen.dart` | Multi-section creation form, keyword category auto-suggest |
| `EditListingScreen` | `features/listings/screens/edit_listings_screen.dart` | Owner edit incl. multi-image upload |
| `ListingDetailsScreen` | `features/listings/screens/listing_details_screen.dart` | Carousel, reviews, call/WhatsApp, self-renew |
| `MyListingsScreen` | `features/my_listings/screens/my_listings_screen.dart` | Status filters, renew, delete, edit |

> **Known duplication (documented, not a bug to fix silently):** the four
> type-filtered listing screens (`Properties`, `Vehicles`, `Businesses`,
> `Services`) are ~73 % identical to each other. They are intended to converge
> on `CategoryListingsScreen`. A rebuild may consolidate them, provided all four
> routes keep working.

#### Grocery — customer
| Screen | Path | Purpose |
| --- | --- | --- |
| `GroceryHomeScreen` | `features/grocery/screens/grocery_home_screen.dart` | Store list with open/closed by hours; web-only tab |
| `GroceryShopDetailScreen` | `features/grocery/screens/grocery_shop_detail_screen.dart` | Resolve store by id, embed storefront |
| `GroceryStorefront` | `features/grocery/screens/grocery_storefront_screen.dart` | **The catalogue component** (1100 lines, 8 classes): header, quick actions, search, category chips, product grid, product detail dialog, cart bar. Doubles as inline tab body and full store page via `showHeader` / `scrollable` flags |
| `CheckoutScreen` | `features/grocery/screens/checkout_screen.dart` | Address, slot, payment option (UPI / COD), qty steppers, min-order gate, success state |
| `MyOrdersScreen` | `features/grocery/screens/my_orders_screen.dart` | Order history with status chips |
| `OrderTrackingScreen` | `features/grocery/screens/order_tracking_screen.dart` | Realtime tracker + status timeline + cancel/edit + support link |
| `EditOrderScreen` | `features/grocery/screens/edit_order_screen.dart` | Edit an order while still editable |
| `GroceryListUploadScreen` | `features/grocery/screens/grocery_list_upload_screen.dart` | Send a photographed handwritten list to a store |
| `SupportRequestScreen` | `features/grocery/screens/support_request_screen.dart` | Raise a ticket against an order |

#### Grocery — store owner
| Screen | Path | Purpose |
| --- | --- | --- |
| `GroceryOwnerHomeScreen` | `features/grocery/screens/grocery_owner_orders_screen.dart` | Owner dashboard: store, revenue, pending count, quick links |
| `GroceryOwnerOrdersScreen` | same file | Order queue with accept/reject/advance |
| `GroceryOwnerOrderDetailScreen` | same file | Full order detail + status advancement + per-item review |
| `ItemReviewScreen` | same file | Item-level rating/review for a delivered order |
| `GroceryProductsScreen` | `features/grocery/screens/grocery_products_screen.dart` | Product list, search, stock toggle, delete |
| `GroceryProductFormScreen` | same file | Create/edit product incl. MRP |
| `GroceryCategoriesScreen` | `features/grocery/screens/grocery_categories_screen.dart` | Store-scoped category CRUD |
| `GroceryStoreEditScreen` | `features/grocery/screens/grocery_store_edit_screen.dart` | Store profile, geo, hours, min order, delivery fee |
| `GroceryShoppingListDetailScreen` | `features/grocery/screens/grocery_shopping_list_detail_screen.dart` | View/act on one uploaded list |
| `GroceryListRequestsScreen` | `features/grocery/screens/grocery_list_requests_screen.dart` | Thin wrapper over the shared list view |

#### Events — customer
| Screen | Path | Purpose |
| --- | --- | --- |
| `EventsBrowseScreen` | `features/events/screens/events_browse_screen.dart` | Upcoming/past tabs, event tiles, banner. Reached from home + notification deep link |
| `EventDetailsScreen` | `features/events/screens/event_details_screen.dart` | Hero banner, date/venue, per-tier price cards |
| `TicketSelectionScreen` | `features/events/screens/ticket_selection_screen.dart` | Quantity steppers, availability caps, running total |
| `CustomerDetailsScreen` | `features/events/screens/customer_details_screen.dart` | Name + mobile, pre-filled from profile |
| `BookingSummaryScreen` | `features/events/screens/booking_summary_screen.dart` | Review items, fees, discount, total; confirm |
| `PaymentScreen` | `features/events/screens/payment_screen.dart` | Open Razorpay sheet for a pending booking |
| `BookingSuccessScreen` | `features/events/screens/booking_success_screen.dart` | Confirmation + booking no + CTA to tickets |
| `MyTicketsScreen` | `features/events/screens/my_tickets_screen.dart` | Past + upcoming tickets; login prompt when signed out |
| `DigitalTicketScreen` | `features/events/screens/digital_ticket_screen.dart` | QR in a `RepaintBoundary`; download + share |

#### Events — admin
| Screen | Path | Purpose |
| --- | --- | --- |
| `AdminEventsHubScreen` | `features/events/admin/admin_events_hub_screen.dart` | 5-tile landing |
| `AdminEventsListScreen` | `features/events/admin/admin_events_list_screen.dart` | Event CRUD, live/ended, upcoming/past |
| `AdminEventFormScreen` | `features/events/admin/admin_event_form_screen.dart` | Event meta, banner, schedule, venue, ticket-type rows |
| `TicketTypeEditSheet` | `features/events/admin/ticket_type_edit_sheet.dart` | Bottom sheet for one ticket type |
| `AdminEventDetailScreen` | `features/events/admin/admin_event_detail_screen.dart` | Publish/unpublish + links to bookings and tickets |
| `AdminBookingsScreen` | `features/events/admin/admin_bookings_screen.dart` | All bookings, optionally filtered to one event |
| `AdminBookingDetailScreen` | `features/events/admin/admin_booking_detail_screen.dart` | Booking record + attendee info |
| `AdminTicketsScreen` | `features/events/admin/admin_tickets_screen.dart` | Issued tickets, QR + attendee data |
| `AdminQrScannerScreen` | `features/events/admin/admin_qr_scanner_screen.dart` | Camera gate redemption + manual entry fallback |
| `AdminReportsScreen` | `features/events/admin/admin_reports_screen.dart` | Sales / ticket reports |

#### Platform admin — `AdminScreen` hub (15 tiles)
| Screen | Path | Purpose |
| --- | --- | --- |
| `AdminScreen` | `features/admin/screens/admin_dashboard_screen.dart` | Hub + live stats via `AnalyticsService` |
| `AdminListingsScreen` | `features/admin/screens/admin_listings_screen.dart` | Moderation: pending/approved/rejected/expired tabs, approve/reject with reason, edit, delete, bulk |
| `AnalyticsScreen` | `features/admin/screens/analytics_screen.dart` | District analytics, per-type and per-category breakdowns |
| `ContactAnalyticsScreen` | `features/admin/screens/contact_analytics_screen.dart` | Call/WhatsApp click-through per listing |
| `BannerManagerScreen` | `features/admin/screens/banner_manager_screen.dart` | Banner CRUD, reorder, activate, link type; cap 20 |
| `HomeSectionsAdminScreen` | `features/admin/screens/home_sections_admin_screen.dart` | Home section CRUD + reorder |
| `NotificationCenterScreen` | `features/admin/screens/notification_center_screen.dart` | Compose/send broadcast, manage `notification_pool`, view history |
| `ReviewsAdminScreen` | `features/admin/screens/reviews_admin_screen.dart` | Moderate listing and grocery item reviews |
| `SuggestionsAdminScreen` | `features/admin/screens/suggestions_admin_screen.dart` | Review/vote/delete feature requests |
| `ResetPasswordAdminScreen` | `features/admin/screens/reset_password_admin_screen.dart` | Set any user's password via `admin_reset_password` |
| `StoreVendorsAdminScreen` | `features/admin/screens/store_vendors_admin_screen.dart` | List/create/edit all stores, assign vendors, toggle status |
| `AdminShoppingListsScreen` | `features/admin/screens/admin_shopping_lists_screen.dart` | All stores' shopping lists, admin-only delete |
| `ImageRecompressScreen` | `features/admin/screens/image_recompress_screen.dart` | Batch recompress the `listings` bucket with a progress bar |

> **The client does not gate `AdminScreen`.** Authorization is enforced by
> row-level RLS: every tile's query returns nothing for a non-admin. This is
> deliberate — a client-side gate would be cosmetic.

---

## 6. Feature specification

Each feature below states: **purpose → user stories → behaviour → acceptance
criteria**. "MUST" is a hard requirement; "SHOULD" is a strong default.

---

### 6.1 Identity and authentication

#### 6.1.1 The synthetic-email scheme

**Problem.** Supabase GoTrue authenticates by email. The product is phone-first:
a resident thinks in terms of a 10-digit mobile number, not an address.

**Solution.** The app never shows an email field. It synthesises an email from the
phone number and uses Supabase email/password auth behind the scenes.

```
<10-digit phone number>@onedistrict.app
```

- Domain constant: `kAuthEmailDomain = 'onedistrict.app'` in
  `lib/core/constants/app_constants.dart`
- The same domain is hardcoded in SQL inside `check_phone_exists`
  (`031_missing_rpcs_setup.sql`)
- Admin identity: `kAdminEmail = '7398500509@onedistrict.app'` in
  `lib/core/constants/app_constants.dart`, matched against
  `auth.jwt() ->> 'email'`

> **Critical invariant.** A Postgres function cannot read a Dart constant. The
> domain is duplicated in `031_missing_rpcs_setup.sql`. **If the domain changes,
> the SQL must change in the same commit** or every login silently breaks
> (the function returns `false`, the app reports "phone not registered", and no
> real credential is ever checked).

**Phone normalisation.** The client strips the number to digits before
synthesising, so `+91 98765 43210`, `9876543210` and `098765 43210` all resolve to
the same account. Note: the SQL `check_phone_exists` trims whitespace but does
**not** strip a `+91` prefix — leading-`+`/country-code input must be normalised
client-side.

#### 6.1.2 Login (`LoginScreen`)

**Behaviour**
1. Collect phone + password.
2. Normalise the phone to digits; build the synthetic email.
3. Call `rpc('check_phone_exists', {p_phone})`.
   - `false` → show "This number is not registered", offer Signup. Do **not**
     attempt `signInWithPassword`.
   - `true` → `signInWithPassword(email:, password:)`.
4. On success: if constructed with `popOnSuccess: true`, `Navigator.pop(context)`
   so the interrupted action resumes; otherwise stay.
5. On failure: generic message. Never show the raw Auth error.

> **Why step 3 exists.** `check_phone_exists` is a deliberate, narrow
> account-enumeration oracle — it returns a boolean and nothing else (no id, no
> email, no profile). It is `SECURITY DEFINER` and is the only one of the four
> functions in `031` granted to `anon`. It is a deliberate trade: the product needs
> to tell a first-time user "register" instead of "wrong password".

**Acceptance criteria**
- AC-1.1 A signed-out user tapping any gated action sees a "Login / Create
  Account" dialog offering both `LoginScreen` and `SignupScreen`.
- AC-1.2 `requireLogin(context)` returns `true` when signed in and `false`
  otherwise, so the caller can abort its side effect.
- AC-1.3 After a successful gated login the user returns to the exact screen and
  action that triggered the gate.
- AC-1.4 No screen in the app displays a raw Postgres or Auth error string.

#### 6.1.3 Signup (`SignupScreen`)

**Behaviour**
1. Collect name, phone, password, confirm password.
2. `supabase.auth.signUp(email: '<phone>@onedistrict.app', password:, options:
   UserAttributes(name: <name>))`.
3. Write `{id, name, phone}` into `public.profiles` (column-level grant — see
   §15.4). The name is *also* written into `user_metadata` so the auth JWT
   carries it.
4. Push `LoginScreen`.

**Acceptance criteria**
- AC-1.5 Signup inserts a `public.profiles` row. The client never writes `role`
  (not permitted since `030`).
- AC-1.6 Password confirmation mismatch blocks submission with an inline error.

#### 6.1.4 Forgot password (`ForgotPasswordScreen`)

Calls `supabase.auth.resetPasswordForEmail('<phone>@onedistrict.app')`. Since the
address is synthetic and the admin account is a real inbox, reset mail only
reliably reaches accounts whose admin has set a password — the admin path is
`ResetPasswordAdminScreen` (§6.13.10).

#### 6.1.5 Profile auto-provisioning

`handle_new_user()` is an `AFTER INSERT` trigger on `auth.users`:

```sql
LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
-- INSERT INTO public.user_profiles (id, email) VALUES (NEW.id, NEW.email)
```

`public.profiles` is **not** auto-created; the client inserts it during signup.
Both tables must exist (see §10.1).

#### 6.1.6 Session state

`AuthProvider extends ChangeNotifier` (`features/auth/providers/auth_provider.dart`)
is a read-only mirror of `Supabase.instance.client.auth.currentUser`:

| Member | Meaning |
| --- | --- |
| `user` | `User?` |
| `isLoggedIn` | `user != null` |
| `isInitialized` | first auth-state callback has fired |

It subscribes to `onAuthStateChange` and notifies. It performs no network I/O.
Admin checks in the client (`userMetadata['is_admin'] == true ||
email == kAdminEmail`) are for **UI affordance only** — see §15.2.

---

### 6.2 Home dashboard

**Purpose.** Give a returning resident their content in one scroll, and give a
first-time visitor a reason to keep scrolling.

**Composition, top to bottom**
1. **Banner carousel** — auto-rotating, from the `banners` table. Nothing is
   hardcoded. Tapping a banner with `link_type = 'event'` pushes
   `EventsBrowseScreen`; `link_type = 'url'` opens the URL. Cache key
   `home_banners`, `CacheService` 30-min TTL.
2. **Greeting banner** — time-of-day greeting plus festival wishes, from
   `FriendlyGreeting`. Navratri, Diwali, Holi, New Year, Independence Day,
   Christmas. Bilingual. The same `FriendlyGreeting` powers local notification
   copy, so the two never disagree.
3. **Dynamic home sections** — rows from `home_sections`, filtered
   `enabled = true`, ordered by `sort_order`. Three `section_type` values:
   `category`, `type`, `group`.
4. **Category tile grid** — driven by the same `home_sections` `category` rows.
5. **Featured carousel** — `listings` where `featured = true`, with a gold
   `★ FEATURED` corner ribbon (`GoldenStrip`).
6. **Most Viewed carousel** — ordered by `views DESC`.
7. **Suggestion center card** — the top-voted entry from the `v_suggestions`
   view.

**Pull to refresh** calls `refreshHome()` and invalidates the caches.

**Data-driven home sections (seeded shape)**

| `sort_order` | `title` | `section_type` | `section_value` | `enabled` |
| --- | --- | --- | --- | --- |
| 1–10 | 10 category names | `category` | category name | `true` |
| 11 | Wedding & Events | `group` | `wedding` | `true` |
| 100–135 | 36 further category names | `category` | category name | `false` |

**Acceptance criteria**
- AC-2.1 With zero banners in the database, the carousel section is absent — the
  app must not crash or reserve space.
- AC-2.2 Toggling a `home_sections` row's `enabled` changes the live home page
  with no app release.
- AC-2.3 A banner pointing at an event opens the events browse screen; a banner
  with a URL opens it externally.
- AC-2.4 `BannerService.maxBanners = 20`. The admin UI must refuse the 21st.
- AC-2.5 Banner images are stored in the `listings` bucket under the `banners/`
  path prefix, SHA-256 deduplicated like every other upload.

---

### 6.3 Categories and listing discovery

#### 6.3.1 The category catalogue

`lib/core/constants/categories.dart` holds **50 `CategoryItem`s**, each with
`name`, `icon`, `color`, `type`, `keywords` (including common misspellings) and
`isPredefined`. Adding an entry makes it selectable everywhere with **no database
change**. This is the single most important extension point in the product.

Each item maps to one of the four listing `type` values:

| `type` | Meaning | Dedicated screen |
| --- | --- | --- |
| `Property` | Property for rent/sale | `PropertiesScreen` |
| `Vehicle` | Cars, bikes, commercial vehicles | `VehiclesScreen` |
| `Business` | Shops, offices, factories | `BusinessesScreen` |
| `Service` | Trades, professionals, event services | `ServicesScreen` |

Representative categories: Property, Vehicle, Business, Service, Wedding & Events,
Banquet Hall, Tent House, Decorator, Catering Service, Makeup, Photography,
Pandit Ji, Electrician, Plumber, Carpenter, AC Repair, Mobile Repair, Salon,
Clinic, Hospital, School, College, Coaching, Hotel, Restaurant, dhaba, Bakery,
Sweet Shop, Jewellery, Cloth House, Furniture, Electronics, Hardware, Flower
Shop, Fireworks, Grocery, General Store, Doctor, Veterinary, Insurance, Real
Estate Agent, Travel Agency, Gym, Yoga Trainer, Event Organiser, Music & Sound,
CCTV, Pest Control, Cleaning Service, Painter.

#### 6.3.2 Category browsing

`AllCategoriesScreen` renders the grid. Tapping a tile pushes
`CategoryListingsScreen(category: <name>)`; the overflow tile pushes
`OtherCategoriesScreen`. `WeddingEventsScreen` is special-cased: it groups
sub-vendors (tent house, décor, catering, makeup …) and pushes
`CategoryListingsScreen` per sub-category.

`CategoryListingsScreen` is the reference implementation of listing browsing:

| Aspect | Behaviour |
| --- | --- |
| Query | `listings` where `category = <name>`, `status = 'approved'`, not expired |
| Caching | `CacheService`, 30-min TTL, `invalidateByPrefix` on write |
| Pagination | Infinite scroll, page size 20 |
| Featured | `GoldenStrip` ribbon when `featured = true` |
| Rating | `RatingBadge`; renders `SizedBox.shrink()` when unrated |
| Layout | `ResponsiveContent(maxWidth: 1200)`; breakpoints at 900px |
| Placeholder | `ImagePlaceholder` — **static, not animated**, so long lists do not hammer the rasterizer |

#### 6.3.3 Search (`SearchScreen`)

- Debounced full-text search. Uses the `search_listings(text)` RPC, which
  combines `ILIKE` substring matching with `pg_trgm` similarity:
  - `title ILIKE %q%` OR `location ILIKE %q%` OR `category ILIKE %q%`, or
  - `word_similarity(lower(title), lower(q)) > 0.3`, or
  - `similarity(lower(location), lower(q)) > 0.3`, or
  - `similarity(lower(category), lower(q)) > 0.3`
- Server ranks: exact title prefix first (`CASE WHEN title ILIKE q||'%' THEN 0
  ELSE 1 END`), then `word_similarity DESC`, then `created_at DESC`. Hard cap 100
  rows.
- Server-side filter: `status = 'approved'` and
  `(expires_at IS NULL OR expires_at > now())`.
- Client: Featured strip, result cards, paginated "Load More".

**Acceptance criteria**
- AC-3.1 An expired or non-approved listing never appears in search, category
  browse, home carousels, or featured strips.
- AC-3.2 A typo still returns results via trigram similarity.
- AC-3.3 Search works while signed out.

---

### 6.4 Listings — creation, ownership, moderation

#### 6.4.1 The `listings` row

Written by the client on create:

```json
{
  "user_id": "<auth.uid()>",
  "title": "<sanitised>",
  "description": "<sanitised>",
  "category": "<selected CategoryItem.name>",
  "type": "<CategoryItem.type: Property|Vehicle|Business|Service>",
  "district": "<selected district>",
  "location": "<sanitised>",
  "phone": "<sanitised>",
  "price": "<sanitised text>",
  "image_url": "<comma-separated URLs>",
  "status": "pending"
}
```

Server-maintained: `views`, `avg_rating`, `rating_count`, `expires_at`,
`activated_at`, `last_renewed_at`, `renewal_count`, `plan_type`, `featured`,
`rejection_reason`.

**Sanitisation.** Title, description, location, phone and price are all passed
through a client-side sanitiser before insert.

#### 6.4.2 Status lifecycle

```
          submit                admin approves
  (none) ────────▶ pending ─────────────────────▶ approved ──(30 days)──▶ expired
                       │                            │  ▲                    │
                       │ admin rejects              │  │ renew (+30d)        │ renew
                       ▼                            │  └────────────────────┘
                    rejected                        │
                                                    admin rejects
                                                       ▼
                                                  rejected
```

- A new listing is always `pending`. It is invisible to browse/search until an
  admin approves it.
- Approval triggers `set_activated_at_on_approval()`, a `BEFORE UPDATE` trigger
  that — **only on the first transition into `approved`** — sets
  `activated_at = now()`, `expires_at = now() + 30 days`, `last_renewed_at =
  now()`. Guard: `OLD.status IS DISTINCT FROM 'approved'`.
  *Why:* `expires_at` has an INSERT-time default of `now() + 30 days`, so a
  listing left pending for a week would burn a week of its paid window before it
  ever went live.
- Rejection records `rejection_reason` and is visible to the owner in
  `MyListingsScreen`.
- Feature toggling is admin-only (`.update({'featured': !current})`).

#### 6.4.3 `MyListingsScreen` (owner)

Filter chips: **pending / approved / rejected / expired**. Per listing:
expiry status badge, **Renew (+30 days)**, **Edit**, **Delete**.

**Renewal** calls `renew_listing_for_owner(listing_id)`, which:
1. Authorises the caller as owner (`listings.user_id = auth.uid()`) or admin.
2. `expires_at = GREATEST(COALESCE(expires_at, now()), now()) + interval '30 days'`
   — renewing early never wastes days.
3. Increments `renewal_count`, sets `last_renewed_at`, and **forces
   `status = 'approved'`** (renewing a rejected listing reactivates it).
4. Upserts a `renewed` row into the `expiry_notifications` ledger.

#### 6.4.4 Admin moderation (`AdminListingsScreen`)

- Tabs: pending / approved / rejected / expired.
- Approve (`status = 'approved'`), Reject (with a reason → `rejection_reason`),
  Edit (full edit form), Delete, plus bulk actions.
- Every mutation calls `CacheService.invalidateAll()`.
- Approving is what sets the 30-day clock (§6.4.2).

**Acceptance criteria**
- AC-4.1 A listing created by a signed-out user is impossible — `AddListingScreen`
  is behind `requireLogin`.
- AC-4.2 A user can only edit or delete their own listing. A user can only renew
  their own listing. Both are enforced by RLS / the RPC, not by the client.
- AC-4.3 Approving a listing sets its expiry to exactly 30 days from the approval
  moment, not from submission.
- AC-4.4 Re-approving an already-approved listing does **not** extend its expiry
  (the `OLD.status IS DISTINCT FROM 'approved'` guard).

---

### 6.5 Reviews and ratings

**Model.** `listing_reviews(id, listing_id, user_id, user_email, rating, comment,
created_at)`, with `CHECK (rating BETWEEN 1 AND 5)`.

**Rules**
- One review per user per listing. A user may UPDATE their own (rating must stay
  in 1–5) or DELETE their own. Admins may DELETE any.
- Public read. Insert requires `authenticated`.

**Aggregate sync.** A trigger `trg_refresh_listing_rating` fires
`AFTER INSERT OR UPDATE OR DELETE` and calls `refresh_listing_rating(listing_id)`,
which recomputes `listings.rating_count = count(*)` and
`listings.avg_rating = COALESCE(round(avg(rating), 1), 0)`.

**Robustness requirement (learned the hard way).** The trigger body and
`refresh_listing_rating` are each wrapped in `BEGIN … EXCEPTION WHEN OTHERS THEN
NULL; END`. A snapshot failure must never roll back the user's review write.
This was migration `002_review_fix.sql`; do not "simplify" the exception block
away.

**Display.** `RatingBadge` shows stars plus `avg_rating` and `rating_count`.
`ListingDetailsScreen` shows the full review list and hosts the add-review flow.

**Admin.** `ReviewsAdminScreen` moderates both `listing_reviews` and grocery item
reviews.

**Acceptance criteria**
- AC-5.1 Writing a review immediately updates the listing's star badge.
- AC-5.2 Deleting the last review returns the badge to its unrated state.
- AC-5.3 A review write succeeds even if the aggregate recompute fails.

---

### 6.6 Listing expiry and reminders

**Model.** `expires_at` (end of life), `activated_at` (approval moment),
`last_renewed_at`, `renewal_count`, `plan_type`
(`free` | `basic` | `premium`, default `free` — a future payment gate, not a
paywall today).

**Computed status**, in the `v_listing_expiry_status` view:

| Status | Condition |
| --- | --- |
| *(passes through `status`)* | `listings.status <> 'approved'` → reports `pending` / `rejected` |
| `active` | `expires_at IS NULL` **or** `expires_at > now() + 7 days` |
| `expiring_soon` | `now() < expires_at <= now() + 7 days` |
| `expired` | `expires_at <= now()` |

`days_remaining = EXTRACT(DAY FROM (expires_at - now()))::int` — **truncating**,
so it reads `0` for anything under 24 hours left, and never negative.

**Reminder schedule** (`check_expiry_reminders()`):

| Bucket | `days_until` | `reminder_type` | Title |
| --- | --- | --- | --- |
| 0 | 0 | `expired` | Listing Expired |
| 1 | 1 | `1_day` | Listing Expiring Tomorrow |
| 2–3 | ≤3 | `3_days` | Listing Expiring Soon |
| 4–7 | ≤7 | `7_days` | Expiry Reminder |
| — | ≥8 | *(skipped)* | — |

Dedupe ledger: `expiry_notifications` with
`UNIQUE(listing_id, reminder_type)`. A reminder is inserted once per
(per-type) pair; re-running the function will not re-notify.

Notification rows are written to `notifications` with `sent_by = <owner uid>`.

**Renewal RPCs** (four overlapping paths — a rebuild should keep only the two
that are used and document the removal):

| RPC | Who | Sets `status = 'approved'`? | Writes ledger? | Called by client? |
| --- | --- | --- | --- | --- |
| `renew_listing(bigint)` | owner or admin | no | no | no (legacy) |
| `renew_listing_for_owner(bigint)` | owner or admin | **yes** | **yes** | **yes** |
| `admin_bulk_renew(bigint[])` | admin only | yes | no | admin screen |
| `admin_set_expiry(bigint, timestamptz)` | admin only | n/a | no | admin screen |

**Acceptance criteria**
- AC-6.1 An expired listing disappears from all public surfaces within one
  refresh.
- AC-6.2 The owner sees an `expiring_soon` badge at 7 days and can renew
  themselves without contacting an admin.
- AC-6.3 The same reminder is never sent twice for the same listing and bucket.
- AC-6.4 A 30-day renewal never shortens a listing's remaining life.

---

### 6.7 Grocery — catalogue and storefront (customer)

#### 6.7.1 Store discovery

`GroceryHomeScreen` lists all `grocery_shops` with `is_active = true`. Each store
card shows:

- name, image, location, description
- **Open / Closed derived from `opening_hours` and `closing_hours`** — the current
  local time is compared against the store's hours, and the card shows an open /
  closed chip plus a next-open time when closed. Hours are stored as free-text
  strings and parsed by a tolerant helper that accepts `09:30 PM`, `9 am`, `1730`
  and similar.
- A `GroceryCartBar` pinned to the bottom whenever the cart is non-empty.

Tapping a store pushes `GroceryShopDetailScreen`, which resolves the store by id
and embeds `GroceryStorefront`.

> **Important behavioural note (v1.0.4):** grocery **ordering** is held on hold
> pending a payment audit. Browsing the catalogue and store pages is live; the
> checkout path is gated. See §20.

#### 6.7.2 The storefront

`GroceryStorefront` (1100 lines, 8 classes) is the shared catalogue component. It
serves double duty:

| Mode | Flags | Where used |
| --- | --- | --- |
| Inline tab body | `showHeader: false` | The Grocery bottom-nav tab on web |
| Full store page | `showHeader: true` | `GroceryShopDetailScreen` |

**Sections**
1. `_StoreHeader` — name, image, address, hours, delivery info, min order, phone.
2. `_QuickActionButton` row — call the store, view orders, request a list.
3. `_SearchField` — client-side filter over the loaded catalogue.
4. Category `_CategoryChip` row — filters by `grocery_categories` /
   `grocery_subcategories`.
5. `GroceryProductCard` grid — name, brand, unit, `GroceryPrice`, stock state,
   add-to-cart.
6. `_ProductDetailDialog` — larger image, full description, quantity stepper.

**Product data source.** `GroceryService.fetchProducts` reads **only** through the
`v_grocery_catalog` view (see §10.6). The view filters
`is_hidden = false AND is_available = true` and joins category / subcategory
names. This is the single read path; bypassing it would leak hidden products.

#### 6.7.3 The price widget — `GroceryPrice`

**One widget renders every grocery price in the app.** It is reused by the
catalogue, the cart, and the order lines, and takes primitives rather than models
so order lines (which have `mrp_at_order = NULL`) share the same rendering.

```
if mrp != null && mrp > price && mrp > 0:
    ₹<price>   [strike-through ₹<mrp>]   [<discount>% OFF pill]
else:
    ₹<price>
```

The discount pill is green (`AppColors.discount`, which is deliberately the same
as `AppColors.success`). `discount_percent` is computed server-side on
`v_grocery_catalog` and is `NULL` — never a bogus `0` — when there is no real
discount.

**MRP is display-only.** `grocery_products.mrp` never enters any total. All money
math uses `price`.

#### 6.7.4 The cart

`GroceryCartProvider extends ChangeNotifier` — the app's only persistent
client-side state. Registered at the **root** (`AppProviders`) so the cart
survives navigation and tab switches.

| API | Behaviour |
| --- | --- |
| `items` | `Map<int, CartItem>` keyed by product id |
| `count` / `totalQty` / `subtotal` / `isEmpty` | Derived getters |
| `add(product, qty)` | Insert or increment |
| `setQty(id, qty)` | Absolute set; `qty <= 0` removes |
| `decrement(id)` / `remove(id)` | Relative / hard remove |
| `replaceAll(items)` | Wholesale replacement — used by `EditOrderScreen` |
| `clear()` | Empty the cart |

> **Single-store cart.** The cart is keyed by product id only. It does not track
> which store each item came from, so switching stores mid-cart mixes catalogues.
> A rebuild should either key by `(storeId, productId)` or clear the cart on store
> change. See §20.

#### 6.7.5 Shopping list upload (send-a-list)

A resident who has a handwritten list photographs it and sends it to a store
instead of transcribing 20 items.

1. `GroceryListUploadScreen`: pick image(s) → compress → dedup → upload to the
   `grocery-lists` bucket.
2. `grocery_list_requests` row: `store_id`, `user_id`, `customer_name`,
   `customer_phone`, `image_url`, `note`, `status = 'pending'`.
3. Trigger `trg_list_request_notify` fires `AFTER INSERT` and notifies the store
   owner (`NEW_LIST`) and the admin.
4. The store reviews the list in `GroceryShoppingListsView`, optionally converts
   it into a real order, and sets `status` and `feedback`.
5. Trigger fires again `AFTER UPDATE OF status, feedback` and notifies the
   customer (`LIST_FEEDBACK`): `"Store replied: <feedback>"`, or
   `"Your shopping list status is now: <status>"` when no feedback is given.

`GroceryShoppingListsView` is a reusable browser with a `_DateFilter`
(today / week / all), search and status filters, used by both the store-owner
screen (`storeId: <id>`) and the admin screen (`storeId: null`).

**Deletion is admin-only at the database layer** — deliberately. Store owners get
a 403 even from a crafted client. See §12.6.

#### 6.7.6 Support requests

`SupportRequestScreen` raises a ticket against a specific order.

`issue_type` domain: `order_delayed`, `missing_item`, `wrong_item`,
`damaged_item`, `payment_issue`, `delivery_issue`, `cancel_request`,
`contact_support` (default). Status: `open` → `resolved` → `closed`.

---

### 6.8 Grocery — checkout and payment

`CheckoutScreen` is the largest screen in the app (877 lines).

**Fields**
- Delivery address, landmark, delivery instructions
- Delivery slot / preferred time
- Customer name and phone (pre-filled from the profile)
- Store-picked delivery coordinates for the geofence check
- Payment option: **UPI via Razorpay** or **Cash on Delivery**
- Per-line quantity steppers, with remove
- **Minimum-order gate** when `store.minimum_order_value > 0`

**Placement** calls `grocery_place_order(...)` (§11.2). Validation, pricing and
the payment gate all live in the database.

**Pricing** (as implemented — see §20.3)

| Subtotal | Delivery charge |
| --- | --- |
| `< 2000` | `50` |
| `>= 2000` | `100` |

`total = subtotal + delivery_charge`. Note the `free_delivery_threshold` config
key does the **opposite** of its name: it is a *higher*-charge threshold. See
§20.3.

**Online payment flow**

```
CheckoutScreen
  └─ grocery_place_order(payment_method = 'online')
       → order created with status = AWAITING_PAYMENT
       → store is NOT notified yet
  └─ GroceryService.createRazorpayOrder(order_id)
       └─ POST /functions/v1/grocery-create-order  { order_id }
            · verifies bearer token → user
            · reads grocery_orders via the RLS-scoped user client
            · ownership check, payment_method check, payment_status check
            · amount = round(order.total * 100)  ← from the DB, never the client
            · POST https://api.razorpay.com/v1/orders
            · stamps gateway_order_id (service role)
  └─ RazorpayCheckout.open()   (in-app sheet)
  └─ GroceryService.verifyPayment(order_id, payment_id, signature)
       └─ POST /functions/v1/grocery-verify
            · HMAC-SHA256(order_id + '|' + payment_id, RAZORPAY_KEY_SECRET)
            · idempotency: payment_status = 'paid' → return ok
            · rpc('grocery_confirm_online_payment', …)  ← service role only
                 → payment_status = 'paid'
                 → if status = AWAITING_PAYMENT:
                      → PENDING_STORE_APPROVAL
                      → history: AWAITING_PAYMENT → PENDING_STORE_APPROVAL,
                        role 'system', note 'Payment received — order forwarded to store'
                      → notify store owner NEW_ORDER
                      → notify admin NEW_ORDER
```

**Cash-on-delivery** skips all of the above: the order starts at
`PENDING_STORE_APPROVAL` and the store is notified immediately.

**Card option is deliberately removed.** Checkout offers UPI and COD only.

**Acceptance criteria**
- AC-8.1 An online order is invisible to the store until payment succeeds.
- AC-8.2 The amount charged equals `order.total` as computed by the database. A
  tampered client amount is ignored.
- AC-8.3 A failed or cancelled payment leaves the order at `AWAITING_PAYMENT`,
  still cancelable by the customer, and never reaches the store.
- AC-8.4 Replaying a verify request is safe: the second call returns success
  without duplicating the transition.
- AC-8.5 A customer who does not meet the store's minimum order cannot place the
  order and sees the threshold.

---

### 6.9 Grocery — store owner operations

#### 6.9.1 Owner dashboard (`GroceryOwnerHomeScreen`)

Selects (or auto-resolves) the owner's store, then shows: store name, revenue to
date, pending-order count, and quick links to Orders, Products, Categories, Store
Settings and Shopping Lists.

A store's owner is a single denormalised pointer:
`grocery_shops.store_owner_id = auth.users.id`. There is one owner per store, no
join table and no claim/accept flow. An unassigned store (admin-created, never
assigned) is still visible in `admin_store_vendors()` thanks to a `LEFT JOIN`, so
an admin can always assign a vendor to it.

#### 6.9.2 Order queue (`GroceryOwnerOrdersScreen`)

Each order card exposes exactly the actions legal from its current status, driven
by `grocery_advance_status` (§12.1):

| Current status | Actions offered |
| --- | --- |
| `PENDING_STORE_APPROVAL` | Accept · Reject |
| `STORE_ACCEPTED` | Start preparing |
| `PREPARING` | Mark packed |
| `PACKED` | Out for delivery · Delivery failed |
| `OUT_FOR_DELIVERY` | Delivered · Delivery failed |
| `WAITING_FOR_CUSTOMER_CONFIRMATION` | *(no staff action — waiting on customer)* |
| terminal (`DELIVERED`, `STORE_REJECTED`, `CUSTOMER_CANCELLED`, `DELIVERY_FAILED`) | none |
| any | Add delay |

`out_for_delivery` requires the delivery person's name and phone.

#### 6.9.3 Item availability review (`grocery_review_items`)

A store may find an item out of stock. Rather than failing the whole order, the
staff member marks each line `available` or `unavailable`, and may **propose a
replacement** product from the same store.

Per line the RPC accepts:

```json
{ "item_id": 41, "available": false, "replacement_product_id": 88 }
```

- `available: true` (or key absent) → `availability = 'available'`, all
  replacement fields cleared, `is_customer_approved = true`.
- `available: false` + a valid `replacement_product_id` → `availability =
  'replacement_proposed'`, with `replacement_name`, `replacement_price`,
  `replacement_unit`, `replacement_qty = <original qty>` snapshotted, and
  `is_customer_approved = false`. The replacement must belong to the same store
  and be `is_available AND NOT is_hidden`, else it degrades to `unavailable`.
- otherwise → `availability = 'unavailable'`, `is_customer_approved = false`.

Legal only while `status IN ('STORE_ACCEPTED', 'PREPARING')`.

**Outcome.** If any item is unavailable the order moves to
`WAITING_FOR_CUSTOMER_CONFIRMATION`, the customer gets `ITEM_UNAVAILABLE` and the
store gets `CUSTOMER_CONFIRMATION_REQUIRED`. If all items are available the
status is unchanged and the customer gets `ORDER_UPDATED` ("All items in your
order are available").

**Customer response** (`grocery_customer_confirm`):

- `p_accept = false` → order becomes `CUSTOMER_CANCELLED`; store and admin get
  `ORDER_CANCELLED`.
- `p_accept = true` → repricing happens:
  - `replacement_proposed` lines become `replaced`, `is_customer_approved = true`,
    and contribute `replacement_price × COALESCE(replacement_qty, qty)`.
  - `available` lines contribute `price_at_order × qty`.
  - `unavailable` / `removed` lines are **kept on the record for the receipt but
    contribute `0`**.
  - New `subtotal`, `total = subtotal + delivery_charge`, status →
    `STORE_ACCEPTED`. The customer is notified with the new total.

#### 6.9.4 Order detail and delivery

`GroceryOwnerOrderDetailScreen` shows the full order, the status timeline, the
delivery address, and the status-advancement actions. `ItemReviewScreen` captures
item-level ratings and comments for a delivered order.

#### 6.9.5 Product management

`GroceryProductsScreen` + `GroceryProductFormScreen`.

| Field | Notes |
| --- | --- |
| `name` | Required. Also seeds `grocery_catalog_items` via the sync trigger |
| `category_id`, `subcategory_id` | Store-scoped |
| `price` | **The selling price. All order maths uses this.** |
| `mrp` | Optional, display-only. Shown struck through when `> price` |
| `unit` | `500 g`, `1 L`, `dozen`, `pack` … |
| `brand` | Optional |
| `description`, `image_url` | Optional. Image goes to the `grocery-products` bucket |
| `is_available` | Stock toggle |
| `is_hidden` | Hides without deleting |
| `sort_order` | Manual ordering |

> **`in_stock` is legacy and dead.** Both `in_stock` (from `013`) and
> `is_available` (from `014`) exist on `grocery_products`. Every RPC and the
> catalogue view read `is_available` / `is_hidden` only. A rebuild should keep
> only one flag.

`GroceryCategoriesScreen` provides store-scoped category and subcategory CRUD.

#### 6.9.6 Store settings (`GroceryStoreEditScreen`)

| Field | Column | Notes |
| --- | --- | --- |
| Name | `name` | Required, trimmed |
| Image | `image_url` | `listings` bucket |
| Address | `location` | Free text |
| Latitude / longitude | `latitude`, `longitude` | Enables the service-area geofence |
| Phone | `phone` | |
| Description | `description` | |
| Operating status | `operating_status` | `open` \| `closed` |
| Next open time | `next_open_time` | Shown on a closed card |
| Delivery available | `delivery_available` | `false` blocks checkout |
| Delivery info | `delivery_info` | |
| Delivery window | `expected_delivery_window` | Default `Same-day delivery` |
| Service radius | `service_radius_km` | Default `5` |
| Opening / closing | `opening_hours`, `closing_hours` | Free text, tolerant parser; drives the open/closed chip |
| Minimum order | `minimum_order_value` | `0` = no minimum |
| Active | `is_active` | Hides the store from `GroceryHomeScreen` |
| Delivery charge | `grocery_config.normal_delivery_charge` | Global config, not per store (see §20.3) |

> **RLS constraint on owner writes.** The `grocery_shops` policy has **no
> `DELETE` policy at all**, and its `WITH CHECK` forbids a non-admin owner from
> reassigning `store_owner_id`. A store owner can therefore update their own store
> in place and insert a new store owned by themselves, but **cannot delete a store,
> and cannot hand it to someone else.** Only an admin can. See §15.3.

---

### 6.10 Events and ticketing — customer

#### 6.10.1 Discovery

`EventsBrowseScreen` is the public event list: upcoming / past tabs, event tiles
with banner, date, venue and status, an empty state and an error state. It is
reachable from the home banner tap and from a notification deep link, and it is
public — a signed-out visitor can browse.

`EventDetailsScreen` shows a hero banner (with a designed fallback when
`banner_image` is empty), date / venue / organiser information rows, the
description, and one `_TicketPriceCard` per ticket type with price, availability
and the age rule. Tapping a card starts a booking.

#### 6.10.2 Booking funnel

```
EventDetailsScreen
  └─ TicketSelectionScreen          quantity steppers, caps enforced client-side
       └─ CustomerDetailsScreen     name + mobile, pre-filled from profile/auth
            └─ BookingSummaryScreen  items, fees, discount, total; Confirm
                 └─ PaymentScreen   Razorpay sheet for the pending booking
                      └─ BookingSuccessScreen   booking no + CTA to My Tickets
```

`CustomerDetailsScreen` pre-fills from `profiles.name` and `auth.phone` so a
repeat booking never re-asks. Values are still editable.

#### 6.10.3 Inventory rules

Enforced **server-side, atomically**, in `event_create_booking`:

| Rule | Error |
| --- | --- |
| Caller must be authenticated | `LOGIN_REQUIRED` |
| `p_items` non-empty | `NO_TICKETS_SELECTED` |
| Event exists | `EVENT_NOT_FOUND` |
| Event `status = 'active'` and `event_date >= CURRENT_DATE` | `EVENT_NOT_AVAILABLE` |
| Every `ticket_type_id` exists | `TICKET_TYPE_NOT_FOUND` |
| Ticket type belongs to this event | `WRONG_EVENT_TICKET_TYPE` |
| Ticket type `active` | `TICKET_TYPE_UNAVAILABLE: <name>` |
| `qty <= ticket_type.max_per_order` **per line** | `MAX_PER_ORDER: <name>` |
| `sold_quantity + qty <= total_quantity` (when `total_quantity > 0`; `0` means unlimited) | `SOLD_OUT: <name>` |
| Cumulative `qty <= event.max_tickets_per_order` | `MAX_TICKETS_PER_ORDER` |

Concurrency control is a `SELECT … FOR UPDATE` row lock on each
`event_ticket_types` row before counting. The whole function is one transaction,
so any exception rolls back the booking, its items, its tickets and the
`sold_quantity` increments together.

`qty < 1` entries are **silently skipped**, not rejected. If nothing survives,
the function deletes the shell rows and raises `NO_TICKETS_SELECTED`.

#### 6.10.4 Ticket issuance

One `tickets` row is created per ticket purchased — a ticket is a seat, not a
line.

```
ticket_no   = 'OD-' || UPPER(event_code) || '-' || event_random_code()
qr_value    = ticket_no          (identical by design)
```

`event_random_code()` generates 6 characters from
`ABCDEFGHJKLMNPQRSTUVWXYZ0123456789` (A–Z minus I and O, then 0–9). A collision
loop regenerates while the value already exists in `ticket_no` **or** `qr_value`;
the `UNIQUE` constraints are the real guarantee.

Because `qr_value === ticket_no` and the code is 6 characters from a 34-symbol
alphabet, a ticket number is not practically guessable. The QR is therefore
usable directly as the gate credential with no second lookup table.

#### 6.10.5 Payment (gateway-only)

Online payment is the **only** payment method. Manual UPI, bank transfer and cash
are structurally disabled: `event_payment_settings.upi_id`, `upi_qr_image` and
`bank_details` are forced to `''` and `gateway_enabled` is forced `true` by
migration `021` and its tail migration, and `event_save_payment_settings` ignores
the manual-payment arguments entirely.

```
razorpay-create-order  { booking_id }
  · verifies the bearer token
  · reads bookings via the RLS-scoped user client
  · requires payment_method = 'gateway', payment_status = 'pending',
        booking_status = 'pending'
  · requires event_payment_settings.gateway_enabled = true
        AND gateway_provider = 'razorpay'
  · amount = round(booking.total_amount * 100)   ← from the DB
  · creates the Razorpay order, receipt = booking_no[0..40]
  · rpc('event_gateway_register_order', …)      ← service role only

razorpay-verify  { booking_id, razorpay_order_id, razorpay_payment_id, razorpay_signature }
  · verifies the bearer token
  · binding check: if gateway_order_id is set it must equal razorpay_order_id
  · payment_status must still be 'pending' → else ALREADY_PROCESSED
  · HMAC-SHA256(order_id + '|' + payment_id, RAZORPAY_KEY_SECRET)
    compared with a CONSTANT-TIME compare → 401 SIGNATURE_MISMATCH
  · rpc('event_gateway_confirm', …)             ← service role only
       → booking_status = 'confirmed'
       → payment_status = 'verified'
       → payment_ref = 'RZP:' + payment_id
       → stamps gateway_order_id / gateway_payment_id / gateway_signature
       → notifies the admin
```

Because `event_gateway_confirm` requires `payment_status = 'pending'`, it is
**one-shot**: a replay raises `INVALID_PAYMENT_STATUS`. The Razorpay QR ticket is
immediately usable the moment the confirm succeeds — there is no separate
"verify payment" admin step in the gateway flow.

#### 6.10.6 My tickets and the digital ticket

`MyTicketsScreen` splits past and upcoming. Signed-out users get a
`_LoginPrompt` inline rather than a redirect.

`DigitalTicketScreen` renders the QR inside a `RepaintBoundary` and offers
**Download** and **Share**:

- `TicketImageService.capturePng(GlobalKey)` rasterises the boundary at 3× into
  PNG bytes.
- `TicketTransfer` is a conditional export: `ticket_transfer_io.dart` on native
  (temp file via `path_provider`, `share_plus` to share, `gal` to save to the
  gallery) and `ticket_transfer_web.dart` on web (`XFile.fromData` + `share_plus`
  with `downloadFallbackEnabled: true`).

---

### 6.11 Events — administration and gate operations

#### 6.11.1 Event management

`AdminEventsListScreen` → `AdminEventFormScreen` → `AdminEventDetailScreen`.

`AdminEventFormScreen` (491 lines) captures: event code, name, type, banner,
description, venue name / address / location, latitude / longitude, date, start
and end time, organiser name and contact, status, `featured_on_home`, and
`max_tickets_per_order`, plus a repeating set of ticket-type rows edited through
`TicketTypeEditSheet` (name, description, price, age rule, total quantity, max
per order, active, sort order).

All writes go through `event_upsert_event` / `event_upsert_ticket_type`, which
enforce admin. Notable server behaviours:

- `event_code` is required on create, upper-cased, and **immutable** afterwards.
  Duplicate code → `EVENT_CODE_EXISTS`.
- On update, `banner_image` uses
  `COALESCE(NULLIF(p_banner_image,''), banner_image)` — sending an empty string
  **preserves** the existing image, unlike every other text field.
- A ticket type cannot be moved between events.
- A ticket type with `sold_quantity > 0` cannot be deleted
  (`TICKET_TYPE_HAS_SOLD`).
- An event with bookings cannot be deleted (`EVENT_HAS_BOOKINGS`).

`AdminEventDetailScreen` is the "Event Settings" screen: publish / unpublish, plus
entry points to that event's Bookings and Tickets.

#### 6.11.2 Bookings and reports

`AdminBookingsScreen` shows all bookings or one event's. `AdminBookingDetailScreen`
shows the record and attendee information. `AdminReportsScreen` renders
`event_admin_reports(event_id, from, to)`, which returns four sections:

| Section | Contents |
| --- | --- |
| `overview` | events, total/sold/used/remaining/cancelled tickets, revenue |
| `per_event` | per event: bookings, tickets, used, revenue, `remaining` (`null` = unlimited) |
| `per_ticket_type` | per tier: price, age rule, total, sold, remaining, revenue |
| `per_date` | per day: bookings, tickets, revenue (honours `from` / `to`) |

Revenue counts only bookings that are **both** `booking_status = 'confirmed'` and
`payment_status = 'verified'`.

#### 6.11.3 Gate scanning and redemption

`AdminQrScannerScreen` uses `mobile_scanner` for camera scanning, with a
`_ManualEntryPanel` fallback for typing a ticket number.

**Two-step, deliberately.** The first call is `event_lookup_qr(qr_value,
event_id?)` — a read-only pre-check that classifies the ticket. The second is
`event_mark_ticket_used(ticket_id)` — the actual mutation. The pre-check lets the
gate staff see *why* a ticket is bad before committing.

**Classification precedence** — booking status is checked **first**, so a
never-confirmed ticket is never presented as valid:

| `scan_result` | Message | Meaning |
| --- | --- | --- |
| `booking_not_confirmed` | Payment not verified. Booking is pending. | `booking_status <> 'confirmed'` |
| `active` | Valid ticket. | `ticket_status = 'active'` |
| `already_used` | This ticket was already used. | `ticket_status = 'used'` |
| `cancelled` | Ticket was cancelled. | |
| `refunded` | Ticket was refunded. | |
| `wrong_event` | Ticket belongs to a different event. | `p_event_id` mismatch |
| `invalid` | This ticket could not be verified. | not found, or unclassified |

**Double-scan safety.** `event_mark_ticket_used` performs:

```sql
UPDATE tickets
   SET ticket_status = 'used', used_at = <now>, used_by = auth.uid()
 WHERE id = p_ticket_id AND ticket_status = 'active'
RETURNING id
```

Exactly one concurrent scanner receives a row. The loser re-reads the status and
returns `already_used`. The scanner is therefore safe under simultaneous camera
frames and under two devices on the same ticket.

**Audit.** Every call — including every failure and every miss — writes a
`ticket_scan_logs` row with `ticket_id`, `event_id`, `scanned_by`, `result` and a
human-readable `detail`.

---

### 6.12 Platform administration

`AdminScreen` is a 15-tile hub with live stats from `AnalyticsService`. Tiles map
to the screens listed in §5.4.

| Admin capability | Screen | Server objects |
| --- | --- | --- |
| Listing moderation | `AdminListingsScreen` | `listings` |
| Analytics | `AnalyticsScreen` | `get_user_stats()`, `listings` aggregates |
| Contact analytics | `ContactAnalyticsScreen` | `contact_events` |
| Banners | `BannerManagerScreen` | `banners`, `listings` bucket `banners/` |
| Home sections | `HomeSectionsAdminScreen` | `home_sections` |
| Notifications | `NotificationCenterScreen` | `notifications`, `notification_pool`, `auto_push_log` |
| Reviews | `ReviewsAdminScreen` | `listing_reviews`, grocery item reviews |
| Suggestions | `SuggestionsAdminScreen` | `suggestions`, `suggestion_votes` |
| Password reset | `ResetPasswordAdminScreen` | `admin_reset_password` |
| Store vendors | `StoreVendorsAdminScreen` | `admin_store_vendors`, `admin_search_users`, `admin_assign_store_owner` |
| Shopping lists | `AdminShoppingListsScreen` | `grocery_list_requests` |
| Image recompression | `ImageRecompressScreen` | `listings` bucket |

**Analytics** (`AnalyticsScreen`): total / pending / approved listings, total
users, new users this week (via `get_user_stats()`, falling back to a
`user_profiles` count), plus per-`type` and per-`category` breakdowns.

**Contact analytics** (`ContactAnalyticsScreen`): per-listing call and WhatsApp
click-through totals, from the `contact_events` funnel table.

**Banner management**: upload, reorder via `sort_order`, activate/deactivate, and
set a link type (`url` or `event`, with `event_id`). Capped at
`BannerService.maxBanners = 20`.

**Store vendors** (`StoreVendorsAdminScreen`): lists every store with owner name
and phone via `admin_store_vendors()` (which `LEFT JOIN`s `profiles` so an
unassigned store is still listed), creates/edits any store through
`GroceryStoreEditScreen`, and assigns an owner through a search dialog backed by
`admin_search_users(p_query)` (30 results, phone prefix-anchored, name substring,
never email) → `admin_assign_store_owner(store_id, owner_id)`. Passing
`owner_id = NULL` removes the vendor.

**Image recompression** (`ImageRecompressScreen`): lists every object in the
`listings` bucket and re-compresses it with a progress bar.

---

### 6.13 Community suggestions

A public feature-request board.

**Model.** `suggestions(id, title, description, user_id, user_name, created_at)`
and `suggestion_votes(suggestion_id, user_id, created_at)` with
`PRIMARY KEY (suggestion_id, user_id)` — the composite PK *is* the
one-vote-per-user guarantee.

**View.** `v_suggestions` joins vote counts and is created
`WITH (security_invoker = on)` so underlying RLS applies. It is granted to `anon`
and `authenticated`.

**Rules**
- Public read. Insert requires `authenticated` and `user_id = auth.uid()`.
- Owners may update and delete their own. Admins may delete any.
- One upvote per user, enforced by the composite PK. Un-vote deletes the row.

**UI.** `SuggestionCenterScreen`: submit a suggestion, upvote (one per user),
list with `_SuggestionCard`, status badges for `pending` / `reviewed` / `planned` /
`fulfilled`. The dashboard shows the top-voted entry via `getTopSuggestion()`.

---

### 6.14 Notifications

Three delivery channels, one pipeline. See §16 for the full design.

| Channel | Mechanism | Scope | Platform |
| --- | --- | --- | --- |
| **In-app realtime** | Supabase Realtime on `notifications` + `grocery_orders` | Targeted | All |
| **Push (FCM)** | `device_tokens` → Edge Function → FCM v1 | Broadcast or targeted | Android, iOS |
| **Scheduled local** | `flutter_local_notifications` + `timezone` | Device-local, offline-capable | Android, iOS |

**In-app.** `NotificationService` subscribes to `notifications-channel` and a
grocery channel on `grocery_orders`. Rows become floating snackbars; tapping a
grocery notification opens `OrderTrackingScreen` for that order, tapping a listing
notification opens `ListingDetailsScreen`. `REPLICA IDENTITY FULL` is set on both
tables so UPDATE payloads carry the columns the client filters on.

**Push.** `FCMService` requests permission, upserts the device token into
`device_tokens` (unique per token, `ON CONFLICT`), handles foreground messages,
`getInitialMessage` and tap-through using the injected `navigatorKey`, and
registers a `@pragma('vm:entry-point')` background handler. Skipped entirely on
web.

**Scheduled local.** `AutoNotificationService.scheduleDaily()` builds local
notifications from an `_AutoTemplate` pool in both languages, time-of-day
greetings from `FriendlyGreeting`, and festival-aware copy. Timezone is resolved
with the `timezone` package and the copy follows `LanguageProvider.lastLocaleCode`.
Tap payloads deep-link to `'grocery'` or `'events'`.

**Force update.** `UpdateService.checkForUpdate()` reads the `app_updates` config
and returns `UpdateResult(UpdateStatus, UpdateInfo)`:

| Installed vs config | Result |
| --- | --- |
| `installed < min_version` | forced |
| `installed < latest_version AND force_update` | forced |
| `installed < latest_version` | optional |
| otherwise | none |

Forced ⇒ `ForceUpdateGate` overlays `ForceUpdateScreen` on the entire app — no
dismiss affordance, bilingual title and message, one button: **Update Now** →
Play Store via `url_launcher`.

**Acceptance criteria**
- AC-14.1 A signed-in user who taps a notification lands on the exact order or
  listing, on a cold start from a terminated app.
- AC-14.2 A store owner is notified the moment a paid order arrives, and the
  customer at every subsequent status change.
- AC-14.3 Web receives no push attempt at all.
- AC-14.4 A forced update cannot be dismissed, and the message is readable in
  Hindi.

---

### 6.15 Contact affordances and analytics

**Actions on a listing:** Call and WhatsApp, plus a view counter.

- `ContactUtils.callPhone()` uses `flutter_phone_direct_caller` on native and a
  `tel:` URL on web.
- Every action writes to `contact_events`: `listing_id` (NOT NULL, deliberately
  **no** foreign key so analytics survive listing deletion), denormalised
  `listing_title` and `listing_type`, and `event_type IN ('call','whatsapp')`.
  Listing views are logged too.
- `ContactEventService.logEvent` **fails silently** — tracking must never block
  the user.
- RLS: `anon` and `authenticated` may INSERT; only admins may SELECT. No UPDATE
  or DELETE for anyone — the table is append-only, even for admins.

**Why no foreign key.** A deleted listing's historical click data must remain
reportable, so the analytics funnel is preserved.

---

## 7. Cross-cutting behaviour

### 7.1 The lazy login gate

```dart
// lib/features/auth/utils/auth_gate.dart
bool requireLogin(BuildContext context, {String? message})
```

Returns `true` when the user is signed in. Otherwise it shows a "Login / Create
Account" dialog offering `LoginScreen` and `SignupScreen` and returns `false`, so
the caller aborts its side effect.

**Requirement:** every gated action must call this first and must return early on
`false`. `LoginScreen(popOnSuccess: true)` pops itself on success so the user
returns to the interrupted action.

Gated surfaces: Add Listing tab, Grocery tab, Profile tab, placing an order,
booking tickets, reviewing, renewing a listing, uploading a shopping list, raising
a support ticket, submitting a suggestion, every admin surface.

### 7.2 Error surfacing

```dart
// lib/core/utils/error_message.dart
String userErrorMessage(Object error, {String? fallback})
```

Collapses any technical error into a generic, user-safe string. **No screen may
display a raw Postgres error, a raw Auth error or a stack trace.** This was an
explicit product decision in v1.0.5: users were seeing messages like
`duplicate key value violates unique constraint "..."`.

Server errors are still useful for debugging because they are **logged**, and
because the database writes structured diagnostics (`grocery_push_log`,
`auto_push_log`, `ticket_scan_logs`).

### 7.3 Image pipeline

Every user-supplied image goes through the same three steps:

1. **Pick** — `image_picker` (gallery or camera).
2. **Compress** — `ImageCompressionService.compressBytes()`: JPEG quality 50,
   minimum dimension 800×800, via `compressWithList` (works identically on
   mobile and web). On failure the original bytes are returned, so compression
   never loses an image.
3. **Deduplicate** — `ImageDeduplicationService` computes the SHA-256 of the
   compressed bytes, uploads to `{hash}.jpg` with `upsert: true` and one-year
   cache-control, and returns the public URL. Two residents uploading the same
   photo store one object.

**Image URL format.** `image_url` is a **comma-separated** string. `parseImageUrls()`
splits it, `firstImageUrl()` takes the first, and a helper rewrites Supabase render
URLs.

**Storage buckets**

| Bucket | Public | Contents |
| --- | --- | --- |
| `listings` | yes | Listing photos, banners (`banners/` prefix) |
| `grocery-lists` | yes | Customer-submitted shopping lists |
| `grocery-products` | yes | Grocery product images |

All three: public SELECT, authenticated INSERT / UPDATE / DELETE. There is **no
path-prefix restriction** — any authenticated user can read, overwrite or delete
any object in any bucket. See §20.4.

### 7.4 Caching

`CacheService` is a process-lifetime in-memory `Map<String, List<dynamic>>` with a
30-minute default TTL: `get`, `set`, `invalidate`, `invalidateByPrefix`,
`invalidateAll`. It backs the category grids, search results, reviews and banners.

**Rule:** every admin write to listings, reviews or banners calls
`CacheService.invalidateAll()`. A cache that is not invalidated after a write is a
support ticket.

### 7.5 Force update

`UpdateService` compares `package_info_plus`'s installed version against the
`app_updates` table. `ForceUpdateGate` wraps the whole app in `app.dart`'s
`builder`, so a forced update cannot be bypassed by navigating.

The web build is **not** subject to this gate — it uses the service worker and
`version.json` instead.

### 7.6 SEO on web

The Flutter web bundle is JavaScript, so `index.html` carries the crawlable
content: title, description, canonical URL, Open Graph, Twitter cards and
JSON-LD. The Dart side injects per-screen tags at runtime via a conditional
export: `seo_tags_web.dart` (sets `document.title` and
`meta[name=description]` through `dart:html`) and `seo_tags_io.dart` (a no-op).

**Requirement: changing SEO metadata means editing two places** — `web/index.html`
for the static shell and `lib/core/utils/seo_tags_web.dart` for per-screen tags.

`robots.txt` and `sitemap.xml` exist as real static files. The legal pages are
hand-written HTML, deliberately *outside* the Flutter app, so Google Play and the
Razorpay onboarding review can read them without a JS runtime.

### 7.7 Responsive behaviour

| Breakpoint | Behaviour |
| --- | --- |
| `< 900px` | `BottomNavigationBar`; single-column grids |
| `>= 900px` | `_DesktopTopBar` + `NavigationRail`; multi-column grids; `ResponsiveContent` centres at `maxWidth` |

`ResponsiveLayout.desktopWidth = 900`. `ResponsiveContent` defaults to
`maxWidth: 1200`; the dashboard uses 1200 and the profile uses 520.

---

## 8. Design system

### 8.1 Brand colour tokens — `lib/core/theme/app_colors.dart`

| Token | Hex | Use |
| --- | --- | --- |
| `primary` | `#2563EB` | OneDistrict blue. App seed colour |
| `primaryLight` | `#60A5FA` | Gradient end, light-mode primary |
| `success` | `#16A34A` | Success, in-stock, discount |
| `warning` | `#D97706` | Pending, delayed |
| `danger` | `#EF4444` | Rejected, failed, delete |
| `info` | `#7C3AED` | Informational |
| `teal` | `#0D9488` | Accent |
| `purple` | `#8B5CF6` | Accent |
| `discount` | `#16A34A` | MRP discount pill — intentionally the same green as `success` |

Theme-reactive helpers, used instead of raw colours on dynamic surfaces:

| Helper | Returns |
| --- | --- |
| `primaryOf(context)` | The theme's primary |
| `textSecondary(context)` | Muted text that works in both modes |
| `border(context)` | Subtle divider/outline |
| `chipBorder(context)` | Chip outline |
| `statusTint(context, color)` | The colour at 14 % alpha — chip and badge backgrounds |

Brightness-aware status colours:

| Helper | Light | Dark |
| --- | --- | --- |
| `statusPending` | `#D97706` | `#FBBF24` |
| `statusReviewed` | `#2563EB` | `#60A5FA` |
| `statusFulfilled` | `#16A34A` | `#4ADE80` |
| `statusCancelled` | `#DC2626` | `#F87171` |
| `statusDefault` | `#6B7280` | `#9CA3AF` |

### 8.2 Theme construction — `lib/core/theme/app_theme.dart`

`buildAppTheme(Brightness)`:

- `ColorScheme.fromSeed(seedColor: AppColors.primary)`, `useMaterial3: true`
- `scaffoldBackgroundColor: Colors.transparent` — the app paints its own
  background via `AppBackground`, so the gradient is visible behind every screen.
- Component themes configured once: `appBarTheme` (elevation 0,
  `scrolledUnderElevation` 2), `cardTheme` (radius 14, `outlineVariant` border),
  `dialogTheme` (radius 20, w700 title), `snackBarTheme` (floating,
  `inverseSurface`, radius 12), `inputDecorationTheme` (radius 12, 1.8 px primary
  focus), `dividerTheme`, `iconTheme`, `listTileTheme`, `chipTheme`,
  `segmentedButtonTheme`, `progressIndicatorTheme`, `textSelectionTheme` (25 %
  primary).

Exports `appLightTheme()` and `appDarkTheme()`; `MaterialApp` uses
`ThemeMode.system`.

### 8.3 The app background

`AppBackground` (in `core/widgets/`) wraps every screen:

- A gradient — tinted in light mode, black in dark.
- `_WatermarkPattern` scatters faint `_WmIcon` category glyphs behind the
  content, giving the app depth without an image asset.

### 8.4 Shared widgets

| Widget | File | Purpose |
| --- | --- | --- |
| `AppBackground` | `core/widgets/app_background.dart` | Gradient + watermark shell |
| `ResponsiveContent` / `ResponsiveLayout` | `core/widgets/responsive_content.dart` | Centre and clamp on wide screens |
| `GoldenStrip` | `core/widgets/golden_strip.dart` | Gold `#D4A017` `★ FEATURED` corner ribbon |
| `RatingBadge` | `core/widgets/rating_badge.dart` | Stars + `avg_rating` / `rating_count`; `SizedBox.shrink()` when unrated |
| `ImagePlaceholder` | `core/widgets/image_placeholder.dart` | **Static** placeholder — animated placeholders are banned in long lists |
| `GroceryPrice` | `features/grocery/widgets/grocery_price_text.dart` | The one price renderer, incl. MRP strike-through and discount pill |
| `GroceryShoppingListsView` | `features/grocery/widgets/grocery_shopping_lists_view.dart` | Reusable list-request browser |
| `StatusChip`, `QrPendingPlaceholder`, `QuantityStepper` | `features/events/widgets/event_widgets.dart` | Event UI primitives |
| `LegalText` | `features/profile/widgets/legal_text.dart` | Minimal Markdown renderer (`#`, `##`, `*`, links) for the legal documents |
| `ForceUpdateGate` | `app/widgets/force_update_gate.dart` | Non-dismissable update overlay |
| `NotificationListenerWrapper` | `app/widgets/notification_listener.dart` | Bridges realtime notifications to the auth session |

### 8.5 Hardcoded gradients (reproduce exactly)

| Location | Gradient |
| --- | --- |
| Splash | `#0B1F4E` → `#07122E` |
| Home brand bar / greeting | `#2563EB` → `#60A5FA` |
| Profile header | `#2563EB` → `#3B82F6` |
| Mobile bottom nav | selected `#2563EB`, unselected `Colors.blueGrey`, top corners radius 25, elevation 10 |
| Golden strip | `#D4A017` |

### 8.6 Assets

| Path | Used for |
| --- | --- |
| `assets/images/logo.png` (~22 KB) | Splash, desktop brand bar |
| `assets/images/splash.png` (~115 KB) | Native launch screen |
| `assets/images/property.jpeg` | Listing category fallback |
| `assets/images/vehicle.jpeg` | Listing category fallback |
| `assets/images/services.jpeg` | Listing category fallback |
| `assets/images/business.jpeg` | Listing category fallback |
| `assets/icon/app_icon.png` (~155 KB) | Launcher icon source via `flutter_launcher_icons` |
| `.env` | Bundled as an asset for **mobile only** |

> There is **no `fonts:` family block**. Typography is the Material 3 `textTheme`
> plus ad-hoc `google_fonts` for display text. Most text uses inline
> `TextStyle` literals.

> `assets/icon/app_icon.png` is used by `flutter_launcher_icons` but is **not**
> listed under `assets:` in `pubspec.yaml`. The `assets/assets/images/*`,
> `assets/fonts/` and `assets/shaders/` trees in the working copy are Flutter
> **build output**, not source.

---

## 9. Localisation

### 9.1 Approach

Key-based, single-file, **no ARB and no `gen_l10n`**. `flutter_localizations` is
present only so Material and Cupertino **widgets** localise; all app copy comes
from a hand-maintained map.

| Concern | Implementation |
| --- | --- |
| String table | `lib/l10n/translations.dart` (1437 lines) |
| Structure | `const Map<String, Map<String, String>> translations` — `en` (636 keys) + `hi` (636 keys) |
| Category names | `const Map<String, Map<String, String>> categoryTranslations` — 49 names per locale |
| Runtime | `LanguageProvider extends ChangeNotifier` |
| Access | `Provider.of<LanguageProvider>(context).tr('key')` |
| Placeholders | `trWith('key', {'name': 'Ramesh'})` substitutes `{name}` |
| Category labels | `trCategory(name)` resolves through `categoryTranslations`, falling back to the raw name |
| Fallback | **A missing key renders the key itself, never crashes.** |
| Toggle | `toggleLanguage()` — binary en↔hi |
| Persistence | **None.** Resets to English on every launch (see §20.6) |
| Locales | `supportedLocales: [Locale('en'), Locale('hi')]` hardcoded in `app.dart` |

`LanguageProvider.lastLocaleCode` is a static so the notification scheduler can
read the current language without a `BuildContext`.

### 9.2 Key domains

`nav` (`home`, `grocery`, `search`, `add`, `profile`) · common actions (`cancel`,
`delete`, `save`, `retry`) · auth (`login_create_account`, `not_now`) · listing
CRUD · grocery (all prefixed `od_*`, e.g. `od_my_orders`, `od_track_order`,
`od_status_*`) · admin (`analytics`, `banner_manager`, `home_sections`) · events ·
legal.

### 9.3 Adding a language

Requires editing **both** `translations.dart` and `app.dart`'s `supportedLocales`.
There is no build step and no validation that the two maps have the same keys —
a missing key degrades to the raw key, which is visible but not fatal.

### 9.4 Bilingual content outside the string table

| Content | Where |
| --- | --- |
| Greeting + festival wishes | `lib/core/utils/friendly_greeting.dart` — `good_morning`, `wish_diwali`, Navratri, Holi, New Year, Independence Day, Christmas |
| Notification templates | `AutoNotificationService._AutoTemplate` pool, en + hi |
| Legal documents | `lib/features/profile/constants/legal_documents.dart` — `privacyEn`, `privacyHi`, `termsEn`, `termsHi` as embedded Markdown |
| Update messages | `app_updates.title_en` / `title_hi` / `message_en` / `message_hi` |
| Backend notification copy | English only, in the SQL function bodies. **The server does not localise** — see §20.7 |

---

## 10. Database schema

### 10.1 Migration strategy and the two pre-existing tables

**There is no ORM and no migration runner.** The schema is the accumulated result
of 31 numbered files in `supabase/migrations/`, applied **in strict numeric
order**.

```
supabase/
├── migrations/     # numbered SQL. Apply in order. Never edit after applying.
├── seeds/          # idempotent data loads. Safe to re-run.
├── diagnostics/    # read-only probes. NEVER part of a deploy.
├── rollback/       # emergency reversal scripts
└── superseded/     # historical. DO NOT apply.
```

> **Order is load-bearing.** Several migrations `CREATE OR REPLACE` the same
> Postgres function. Running them out of order silently reverts features — this
> is why `023_grocery_fix_all.sql` sits *before* the Razorpay migrations rather
> than at the end. `029` redefines the grocery catalogue trigger, so re-running
> `020` afterwards requires re-running `029`.

#### ⚠ Two tables are NOT in the migrations

`public.profiles` and `public.listings` were created directly in the Supabase
dashboard and are **not** reproducible from `supabase/migrations/`. A rebuild must
create them first. Both are prerequisites for almost everything.

**`public.profiles`** — user profile; `role` drives admin privilege.

| Column | Type | Notes |
| --- | --- | --- |
| `id` | `uuid` | PK, `= auth.users.id` |
| `name` | `text` | Display name; written by signup |
| `phone` | `text` | The 10-digit number |
| `email` | `text` | |
| `district` | `text` | Writable by the owner |
| `role` | `text` | `'admin'` or null. **Not client-writable** (see §15.4) |
| `created_at` | `timestamptz` | |

RLS: SELECT policies scoped `TO authenticated`. The client inserts
`{id, name, phone}` and updates `{name, phone, district}` — nothing else.

**`public.listings`** — the core discovery table.

| Column | Type | Default | Notes |
| --- | --- | --- | --- |
| `id` | `bigint` identity | — | PK |
| `user_id` | `uuid` | — | `auth.users.id` |
| `title` | `text` | — | |
| `description` | `text` | `''` | |
| `category` | `text` | `''` | Added by `001` |
| `type` | `text` | — | `Property` \| `Vehicle` \| `Business` \| `Service` |
| `district` | `text` | `''` | |
| `location` | `text` | `''` | |
| `phone` | `text` | `''` | |
| `price` | `text` | `''` | Free text, not numeric — a listing price is negotiable |
| `image_url` | `text` | `''` | Comma-separated URLs |
| `status` | `text` | — | `pending` \| `approved` \| `rejected` |
| `rejection_reason` | `text` | `''` | |
| `views` | `int` | `0` | |
| `featured` | `boolean` | `false` | Drives the gold ribbon and the Featured carousel |
| `avg_rating` | `double precision` | `0` | Added by `001`, maintained by trigger |
| `rating_count` | `int` | `0` | Added by `001`, maintained by trigger |
| `expires_at` | `timestamptz` | `now() + 30 days` | |
| `activated_at` | `timestamptz` | — | Approval moment; set by trigger |
| `last_renewed_at` | `timestamptz` | — | |
| `renewal_count` | `int` | `0` | |
| `plan_type` | `text` | `'free'` | `free` \| `basic` \| `premium` — future tiers |
| `created_at` | `timestamptz` | `now()` | |

> **No indexes exist on `listings`** despite it being the hottest table. See
> §20.5.

#### Extensions

```sql
CREATE EXTENSION IF NOT EXISTS pg_trgm;    -- 001, required by search_listings
CREATE EXTENSION IF NOT EXISTS pg_cron;    -- 004
CREATE EXTENSION IF NOT EXISTS pg_net;     -- 004, 022
CREATE EXTENSION IF NOT EXISTS pgcrypto;   -- 006, for crypt()/gen_salt()
```

`pg_net` requires a Pro/Team plan. On the free tier, in-app notifications still
work and only push is skipped.

### 10.2 Identity, platform and moderation tables

| Table | Key columns | Notes |
| --- | --- | --- |
| `user_profiles` | `id uuid PK` → `auth.users` ON DELETE CASCADE, `email text`, `created_at` | Auto-created by `handle_new_user()` |
| `user_sessions` | `id`, `user_id`, `session_start`, `session_end` | `session_end IS NULL` = open session |
| `device_tokens` | `id`, `user_id` NOT NULL FK CASCADE, `token` NOT NULL **UNIQUE**, `platform` default `'android'`, `created_at`, `updated_at` | One row per device |
| `app_updates` | `id`, `latest_version` default `'1.0.0'`, `min_version` default `'1.0.0'`, `force_update` default `false`, `update_url`, `title_en`, `title_hi`, `message_en`, `message_hi`, `active` default `true`, `updated_at` | Single active config row |
| `listing_reviews` | `id`, `listing_id` FK CASCADE nullable, `user_id` FK CASCADE nullable, `user_email` default `''`, `rating int` `CHECK 1..5`, `comment` default `''`, `created_at` | |
| `home_sections` | `id`, `title` NOT NULL, `section_type` default `'category'`, `section_value` NOT NULL, `enabled` default `true`, `sort_order` default `0`, `created_at` | `section_type ∈ category, type, group` |
| `banners` | `id`, `image_url` NOT NULL, `title` default `''`, `link_url` default `''`, `sort_order` default `0`, `active` default `true`, `created_at`, `link_type` default `'url'`, `event_id uuid` FK → `events` ON DELETE SET NULL | Index `idx_banners_active_sort (active, sort_order)` |
| `contact_events` | `id`, `listing_id` **NOT NULL, no FK**, `listing_title` default `''`, `listing_type` default `''`, `event_type` NOT NULL `CHECK IN ('call','whatsapp')`, `created_at` | Append-only. Indexes on `listing_id` and `event_type` |
| `expiry_notifications` | `id`, `listing_id` FK CASCADE nullable, `reminder_type` NOT NULL, `sent_at` | **`UNIQUE(listing_id, reminder_type)`** = the dedupe ledger. Also stores `'renewed'` |
| `suggestions` | `id`, `title` NOT NULL, `description` default `''`, `user_id` FK CASCADE nullable, `user_name` default `''`, `created_at` | |
| `suggestion_votes` | `suggestion_id` FK CASCADE, `user_id` FK CASCADE, `created_at` | **`PRIMARY KEY (suggestion_id, user_id)`** = one vote per user |
| `notifications` | `id`, `title` NOT NULL, `body` default `''`, `image_url` default `''`, `sent_by` FK, `created_at`, `listing_id bigint` (no FK), `notification_type` default `'general'`, `recipient_user_id uuid`, `order_id bigint` | `REPLICA IDENTITY FULL`. In `supabase_realtime`. Indexes on `recipient_user_id`, `order_id`, `notification_type` |
| `notification_pool` | `id`, `title` NOT NULL, `body` NOT NULL, `active` default `true`, `created_at` | Source copy for scheduled auto-push |
| `auto_push_log` | `id`, `pool_message_id` FK, `title`, `body`, `sent_count` default `0`, `failed_count` default `0`, `sent_at` | Delivery audit for `auto-push-notifications` only |

### 10.3 Grocery tables

**`grocery_shops`**

| Column | Type | Default |
| --- | --- | --- |
| `id` | `bigint` identity PK | — |
| `name` | `text` NOT NULL | — |
| `image_url` | `text` | `''` |
| `location` | `text` | `''` |
| `phone` | `text` | `''` |
| `description` | `text` | `''` |
| `is_active` | `boolean` | `true` |
| `created_at` | `timestamptz` | `now()` |
| `store_owner_id` | `uuid` FK → `auth.users` | — |
| `operating_status` | `text` | `'open'` |
| `next_open_time` | `text` | `''` |
| `latitude` / `longitude` | `double precision` | — |
| `service_radius_km` | `numeric(6,2)` | `5` |
| `delivery_available` | `boolean` | `true` |
| `delivery_info` | `text` | `''` |
| `expected_delivery_window` | `text` | `'Same-day delivery'` |
| `opening_hours` / `closing_hours` | `text` | `''` |
| `minimum_order_value` | `numeric(10,2)` | `0` |
| `updated_at` | `timestamptz` | `now()` |

Index `idx_grocery_shops_active (is_active)`. Ownership is a **single
denormalised pointer** — one owner per store, no join table.

**`grocery_products`**

| Column | Type | Default | Notes |
| --- | --- | --- | --- |
| `id` | `bigint` identity PK | — | |
| `shop_id` | `bigint` FK → `grocery_shops` ON DELETE CASCADE | | |
| `name` | `text` NOT NULL | — | |
| `image_url` | `text` | `''` | |
| `price` | `numeric` | `0` | **The selling price. All order maths uses this.** |
| `mrp` | `numeric` | — | Added by `029`. `CHECK (mrp IS NULL OR mrp >= 0)`. **Display-only** |
| `unit` | `text` | `''` | |
| `description` | `text` | `''` | |
| `in_stock` | `boolean` | `true` | **Legacy and dead** — see §20.2 |
| `sort_order` | `int` | `0` | |
| `category_id` | `bigint` FK → `grocery_categories` ON DELETE SET NULL | | |
| `subcategory_id` | `bigint` FK → `grocery_subcategories` ON DELETE SET NULL | | |
| `brand` | `text` | `''` | |
| `is_available` | `boolean` | `true` | The real stock flag |
| `is_hidden` | `boolean` | `false` | |
| `created_at` / `updated_at` | `timestamptz` | `now()` | |

Index `idx_grocery_products_shop_id (shop_id)`.

**`grocery_categories`** — `id`, `store_id` FK CASCADE NOT NULL, `name` NOT NULL,
`sort_order` default `0`, `created_at`. No unique on `(store_id, name)`.

**`grocery_subcategories`** — `id`, `category_id` FK CASCADE NOT NULL, `name`
NOT NULL, `sort_order`, `created_at`.

**`grocery_orders`**

| Column | Type | Default | Notes |
| --- | --- | --- | --- |
| `id` | `bigint` identity PK | — | |
| `order_no` | `text` **UNIQUE** | — | Assigned post-insert: `'OD-GROCERY-' \|\| lpad(id::text, 5, '0')` |
| `customer_id` | `uuid` FK → `auth.users` | — | nullable, no ON DELETE |
| `store_id` | `bigint` NOT NULL FK → `grocery_shops` | — | |
| `order_type` | `text` | `'normal'` | `normal` \| `large` |
| `customer_name` | `text` NOT NULL | — | |
| `customer_phone` | `text` NOT NULL | — | |
| `subtotal` | `numeric(10,2)` | `0` | |
| `delivery_charge` | `numeric(10,2)` | `0` | |
| `total` | `numeric(10,2)` | `0` | |
| `delivery_address` | `text` | `''` | |
| `delivery_landmark` | `text` | `''` | |
| `delivery_lat` / `delivery_lng` | `double precision` | — | |
| `delivery_instructions` | `text` | `''` | |
| `payment_method` | `text` | `'cod'` | `cod` \| `online` |
| `payment_status` | `text` | `'pending'` | `pending` \| `paid` \| `failed` \| `cod` |
| `status` | `text` | `'PENDING_STORE_APPROVAL'` | See §12 |
| `delay_reason` | `text` | `''` | |
| `rejection_reason` | `text` | `''` | |
| `gateway_order_id` / `gateway_payment_id` / `gateway_signature` | `text` | `''` | Razorpay |
| `created_at` / `updated_at` | `timestamptz` | `now()` | |

`REPLICA IDENTITY FULL`; in `supabase_realtime`. **No indexes at all** — see
§20.5.

**`grocery_order_items`** — full price snapshot at order time:

`id`, `order_id` FK CASCADE NOT NULL, `product_id` FK ON DELETE SET NULL,
`product_name` NOT NULL, `product_image` default `''`, `brand` default `''`,
`unit` default `''`, `price_at_order numeric(10,2) NOT NULL`, `qty int NOT NULL
default 1`, `line_total numeric(10,2) NOT NULL default 0`, `availability` default
`'available'`, `replacement_product_id` (no FK), `replacement_name` default `''`,
`replacement_price`, `replacement_unit` default `''`, `replacement_qty`,
`is_customer_approved` default `true`, `mrp_at_order numeric(10,2)` (added by
`029`), `replacement_mrp numeric(10,2)` (added by `029`), `created_at`.

`mrp_at_order` and `replacement_mrp` are populated by a `BEFORE INSERT` trigger
(`fn_grocery_order_item_mrp`) so **no order-writing RPC needs to change** when a
new display-only field is added. This is a deliberate, extensible pattern.

**`grocery_order_status_history`** — append-only audit trail: `id`, `order_id` FK
CASCADE NOT NULL, `from_status` (nullable — the first row is `NULL →
PENDING_STORE_APPROVAL`), `to_status` NOT NULL, `changed_by uuid` (no FK),
`changed_by_role` default `''` (`customer` | `store` | `admin` | `system`),
`note` default `''`, `created_at`.

**`grocery_delivery_details`** — one row per order
(`order_id` **UNIQUE** FK CASCADE, which is what every `ON CONFLICT (order_id)`
upsert relies on): `delivery_person_name`, `delivery_person_phone`,
`dispatched_at`, `delivered_at`, `failed_at`, `failure_reason`, `created_at`.

**`grocery_support_requests`** — `id`, `order_id` FK CASCADE NOT NULL,
`customer_id` FK, `issue_type` default `''`, `message` default `''`, `status`
default `'open'`, `resolution` default `''`, `created_at`, `resolved_at`.

**`grocery_list_requests`** — `id`, `store_id` FK CASCADE NOT NULL, `user_id` FK
ON DELETE SET NULL, `customer_name` default `''`, `customer_phone` default `''`,
`image_url` NOT NULL, `note` default `''`, `status` default `'pending'`,
`feedback` default `''`, `created_at`, `updated_at`. Indexes
`(store_id, created_at DESC)` and `(user_id, created_at DESC)`.

**`grocery_catalog_items`** — global cross-store product registry, maintained
**only** by trigger: `id`, `name` NOT NULL, `name_key text NOT NULL UNIQUE`
(= `lower(btrim(name))`), `suggested_price numeric default 0` (lowest known),
`suggested_mrp numeric`, `unit` default `''`, `brand` default `''`,
`created_at`, `updated_at`. Index `idx_grocery_catalog_name (name)`. RLS: public
SELECT and **no INSERT/UPDATE/DELETE policy at all** — immutable to every client
role.

**`grocery_config`** — key/value operational config:
`id`, `key text NOT NULL UNIQUE`, `value text default ''`, `description`,
`updated_at` (no trigger maintains it).

| key | value | description |
| --- | --- | --- |
| `normal_delivery_charge` | `50` | Delivery charge for normal orders |
| `large_delivery_charge` | `150` | Delivery / monthly orders |
| `free_delivery_threshold` | `2000` | Above this subtotal, charge is ₹100 instead of ₹50 |
| `service_radius_km` | `5` | Default delivery radius |
| `normal_expected_hours` | `6` | Expected window, normal |
| `large_expected_hours` | `24` | Expected window, large |
| `push_function_url` | `https://<project-ref>.supabase.co/functions/v1/order-push-notify` | Edge Function endpoint |

> Only `free_delivery_threshold` and `service_radius_km` are actually read.
> `normal_delivery_charge`, `large_delivery_charge`, `normal_expected_hours` and
> `large_expected_hours` are dead — see §20.3.

**`grocery_push_log`** — `id`, `recipient`, `order_id`, `action`, `result`,
`error`, `created_at`. RLS: `service_role` SELECT only; no INSERT policy (writes
happen inside `SECURITY DEFINER` call chains).

**`grocery_price_list`** — staging table for bulk price loading, created by the
seed scripts: `shop_id bigint NOT NULL` FK CASCADE, `seq int NOT NULL`, `name text
NOT NULL`, `price numeric NOT NULL CHECK (price >= 0)`, `mrp numeric CHECK (mrp
IS NULL OR mrp >= 0)`, `unit text NOT NULL DEFAULT ''`,
`PRIMARY KEY (shop_id, seq)`. RLS enabled with **no policies** (anon is locked
out). The app never reads it. See §17.3.

### 10.4 Events and ticketing tables

**`events`**

| Column | Type | Default | Notes |
| --- | --- | --- | --- |
| `id` | `uuid` PK | `gen_random_uuid()` | |
| `event_code` | `text` **UNIQUE NOT NULL** | — | Short code in the ticket number. **Immutable after create** |
| `event_name` | `text` NOT NULL | — | |
| `event_type` | `text` | `'other'` | `dandiya` \| `concert` \| `movie` \| `sports` \| `exhibition` \| `workshop` \| `college` \| `cultural` \| `other` |
| `banner_image` | `text` | `''` | |
| `description` | `text` | `''` | |
| `venue_name` / `venue_address` / `location` | `text` | `''` | |
| `latitude` / `longitude` | `double precision` | — | |
| `event_date` | `date` | — | |
| `start_time` / `end_time` | `time` | — | |
| `organizer_name` / `organizer_contact` | `text` | `''` | |
| `status` | `text` | `'draft'` | `draft` \| `active` \| `inactive` \| `completed` \| `cancelled` |
| `featured_on_home` | `boolean` | `false` | |
| `max_tickets_per_order` | `int` | `10` | |
| `created_at` / `updated_at` | `timestamptz` | `now()` | |

Indexes `idx_events_status (status)`, `idx_events_date (event_date)`.

**`event_ticket_types`**

| Column | Type | Default | Notes |
| --- | --- | --- | --- |
| `id` | `uuid` PK | `gen_random_uuid()` | |
| `event_id` | `uuid` NOT NULL FK → `events` ON DELETE CASCADE | | A type cannot move between events |
| `name` | `text` NOT NULL | — | **`UNIQUE (event_id, name)`** — the seed conflict target |
| `description` | `text` | `''` | |
| `price` | `numeric(10,2)` NOT NULL | `0` | |
| `age_rule` | `text` | `''` | Free text, e.g. "Girls 10 years or below" |
| `total_quantity` | `int` | `0` | **`0` = unlimited** |
| `sold_quantity` | `int` | `0` | **Maintained by RPCs only — no trigger** |
| `max_per_order` | `int` | `5` | Per line |
| `active` | `boolean` | `true` | |
| `sort_order` | `int` | `0` | |
| `created_at` / `updated_at` | `timestamptz` | `now()` | |

Indexes `idx_ett_event`, `idx_ett_active (event_id, active)`, unique
`uq_ett_event_name`.

**`bookings`**

| Column | Type | Default | Notes |
| --- | --- | --- | --- |
| `id` | `uuid` PK | `gen_random_uuid()` | |
| `booking_no` | `text` **UNIQUE NOT NULL** | — | `'OD-BK-' \|\| lpad(seq, 5, '0')` from `event_booking_no_seq` |
| `user_id` | `uuid` FK → `auth.users` | — | |
| `event_id` | `uuid` NOT NULL FK → `events` | — | **Restrictive** — this is why event deletion is blocked once booked |
| `customer_name` | `text` NOT NULL | — | |
| `mobile` | `text` NOT NULL | — | |
| `email` | `text` | `''` | |
| `total_tickets` | `int` NOT NULL | `0` | |
| `total_amount` | `numeric(10,2)` NOT NULL | `0` | **The amount charged — read server-side, never from the client** |
| `payment_method` | `text` | `'gateway'` | Gateway only |
| `payment_status` | `text` | `'pending'` | `pending` \| `submitted` \| `verified` \| `failed` \| `refunded` |
| `booking_status` | `text` | `'pending'` | `pending` \| `confirmed` \| `cancelled` \| `completed` |
| `payment_ref` | `text` | `''` | `'RZP:<payment_id>'` after gateway confirm |
| `payment_settings_snapshot` | `text` | `''` | Present in the schema, never written |
| `gateway_order_id` / `gateway_payment_id` / `gateway_signature` | `text` | `''` | Added by `024` |
| `created_at` / `updated_at` | `timestamptz` | `now()` | |

Indexes `idx_bookings_user`, `idx_bookings_event`,
`idx_bookings_pay_status (payment_status, booking_status)`, `idx_bookings_created`.

**`booking_items`** — price snapshot: `id`, `booking_id` FK CASCADE NOT NULL,
`event_id` NOT NULL FK, `ticket_type_id` FK ON DELETE SET NULL, `ticket_name`
NOT NULL, `age_rule` default `''`, `unit_price numeric(10,2) NOT NULL default 0`,
`qty int NOT NULL default 1`, `line_total numeric(10,2) NOT NULL default 0`,
`created_at`. Index `idx_booking_items_booking`.

**`tickets`** — one row per seat: `id`, `ticket_no text UNIQUE NOT NULL`
(`OD-<CODE>-<6 chars>`), `qr_value text UNIQUE NOT NULL` (**identical to
`ticket_no` by design**), `booking_id` FK CASCADE NOT NULL, `event_id` NOT NULL
FK, `ticket_type_id` FK ON DELETE SET NULL, `user_id` FK, `customer_name` NOT
NULL, `ticket_status text default 'active'` (`active` | `used` | `cancelled` |
`refunded`), `used_at`, `used_by` FK, `created_at`. Indexes
`idx_tickets_event (event_id, ticket_status)`, `idx_tickets_booking`,
`idx_tickets_user`, `idx_tickets_qr`.

**`event_payment_settings`** — `id`, `event_id uuid NOT NULL UNIQUE` FK CASCADE
(the UNIQUE drives every `ON CONFLICT (event_id)`), `payment_method` default
`'gateway'`, `upi_id` default `''`, `upi_qr_image` default `''`, `bank_details`
default `''`, `instructions`, `gateway_enabled` default `true`,
`gateway_provider` default `'razorpay'`, `gateway_merchant_id`, `currency`
default `'INR'`, `updated_at`.

> The manual-payment columns exist but are **forced to `''` and never read**.
> `event_save_payment_settings` ignores the caller's manual-payment arguments
> entirely. This is the structural enforcement of gateway-only payments.

**`ticket_scan_logs`** — `id bigint identity PK`, `ticket_id` FK ON DELETE SET
NULL, `event_id` (no FK), `scanned_by` (no FK), `result` NOT NULL
(`accepted` | `already_used` | `invalid` | `wrong_event` | `cancelled` |
`refunded` | `booking_not_confirmed`), `detail` default `''`, `created_at`.
Indexes `idx_scan_logs_event (event_id, created_at)`, `idx_scan_logs_ticket`.

### 10.5 Views

| View | Source | `security_invoker` | Purpose |
| --- | --- | --- | --- |
| `v_suggestions` | `007` | **yes** | Suggestions with vote counts |
| `v_listing_expiry_status` | `012` | **yes** (set by `030`) | Listings + computed `expiry_status` and `days_remaining` |
| `v_grocery_catalog` | `020`, redefined by `029` | **yes** (set by `030`) | Products + category names, filtered `is_hidden = false AND is_available = true`, + `mrp` and `discount_percent` |
| `v_grocery_orders` | `014`, redefined by `030` | **yes** (set by `030`) | Orders + store name/operating status + `user_metadata_name` (from `profiles`) + delivery details |
| `v_grocery_order_items` | `014`, redefined by `029` | **yes** (set by `030`) | Order lines + `store_id`, `customer_id`, `order_status`, `mrp_at_order`, `replacement_mrp` |
| `notification_pool_stats` | `004` | **yes** (set by `030`) | Pool messages with `times_sent` and `total_pushes` |

> **`security_invoker = true` is mandatory on all six.** Before `030`, they ran
> with the view owner's rights and bypassed RLS entirely — `v_grocery_orders`
> exposed every customer's name, phone and delivery address to `anon`. A rebuild
> **must** create these views with `security_invoker` from the start, and must
> grant `SELECT` only (never `ALL`).

`discount_percent` on `v_grocery_catalog`:

```sql
CASE WHEN p.mrp IS NOT NULL AND p.mrp > p.price AND p.mrp > 0
     THEN ROUND(((p.mrp - p.price) / p.mrp) * 100, 1)
     ELSE NULL END
```

`NULL` — not `0` — whenever there is no genuine discount, so a product sold at or
above its MRP never renders a misleading badge.

### 10.6 Extensions and scheduled jobs

```sql
-- pg_cron, 004. Fires at :00 of hours 0,3,6,9,12,15,18,21 UTC — 8 runs/day.
SELECT cron.schedule(
  'auto-push-notifications',
  '0 0,3,6,9,12,15,18,21 * * *',
  $$ SELECT net.http_post(
       url     := 'https://<PROJECT_REF>.supabase.co/functions/v1/auto-push-notifications',
       headers := '{"Content-Type":"application/json","apikey":"<SERVICE_ROLE_KEY>"}'::jsonb,
       body    := '{}'::jsonb
     ); $$
);
```

Idempotent via a guarded `cron.unschedule` first. `pg_net` and `pg_cron` are
required; the job is a no-op if `pg_net` is unavailable.

**There are no other scheduled jobs.** No stale-order sweeper, no payment
expiry, no SLA timer, no nightly closeout.

### 10.7 Full table inventory (34 application tables)

```
profiles*          listings*         (pre-existing — NOT in migrations)
user_profiles      user_sessions     device_tokens      app_updates
listing_reviews    home_sections     banners            contact_events
expiry_notifications                 suggestions        suggestion_votes
notifications       notification_pool auto_push_log
grocery_shops      grocery_categories grocery_subcategories
grocery_products   grocery_catalog_items                 grocery_config
grocery_orders     grocery_order_items                    grocery_order_status_history
grocery_delivery_details            grocery_support_requests
grocery_list_requests               grocery_push_log    grocery_price_list
events             event_ticket_types event_payment_settings
bookings           booking_items      tickets            ticket_scan_logs
```

\* created outside `supabase/migrations/`.

---

## 11. RPC catalogue

**Rule (Principle P2):** anything a client must not be able to do by writing rows
directly is a Postgres function. `SECURITY DEFINER` where the function must write
rows the caller cannot write directly; `SET search_path = ''` with fully
schema-qualified bodies wherever Postgres permits it (PG 15+).

**Grant convention.** Every client-facing RPC is granted explicitly and
`PUBLIC` is revoked first, so an inherited default grant can never widen access.

| Convention | Meaning |
| --- | --- |
| `TO authenticated` | Any signed-in user; the function authorises internally |
| `TO anon, authenticated` | Public read |
| `REVOKE … FROM PUBLIC, anon, authenticated` then `TO service_role` | Server-only. Edge Functions only |
| `TO anon, authenticated, service_role` | Deliberately pre-auth (login probe) |

### 11.1 Listings, reviews and moderation

| RPC | Signature | Returns | Granted | Purpose |
| --- | --- | --- | --- | --- |
| `search_listings` | `(search_query text)` | `SETOF listings` | `anon, authenticated` | Approved, unexpired, trigram-ranked search. Cap 100 |
| `increment_views` | `(listing_id bigint)` | `void` | (default) | `views = COALESCE(views,0)+1` |
| `refresh_listing_rating` | `(the_listing_id bigint)` | `void` | (default) | Recompute `avg_rating` / `rating_count`. Never throws |
| `delete_review` | `(review_id bigint)` | `boolean` | `authenticated` | Delete own or admin; recomputes the aggregate inline |
| `get_user_stats` | `()` | `json` | (default) | `{ total, new_last_week }` from `auth.users` |
| `renew_listing` | `(listing_id bigint)` | `boolean` | `authenticated` | Legacy owner/admin renewal. **Does not set status** |
| `renew_listing_for_owner` | `(listing_id bigint)` | `boolean` | `authenticated` | **The self-service path.** Owner/admin; +30d; sets `status='approved'`; writes the `'renewed'` ledger row |
| `admin_bulk_renew` | `(listing_ids bigint[])` | `integer` | `authenticated` | Array renewal. Returns `0` if not admin |
| `admin_set_expiry` | `(listing_id bigint, new_expiry timestamptz)` | `boolean` | `authenticated` | Admin sets an arbitrary expiry, including in the past |
| `check_expiry_reminders` | `()` | `integer` | `service_role` | Bucket + dedupe + notify. Returns the count sent |
| `admin_reset_password` | `(p_phone text, p_password text)` | `boolean` | `authenticated` | Admin sets a password directly via `crypt(p_password, gen_salt('bf',10))` |
| `fn_listing_notify` | trigger | — | — | On approval, insert a `NEW_LISTING` notification |

**Trigger functions**

| Function | Table | Timing | Effect |
| --- | --- | --- | --- |
| `handle_new_user` | `auth.users` | AFTER INSERT | Inserts `user_profiles` |
| `trg_refresh_listing_rating` | `listing_reviews` | AFTER INSERT/UPDATE/DELETE | Recomputes the listing aggregate, never throws |
| `fn_listing_notify` | `listings` | AFTER INSERT **OR UPDATE OF status** | Notifies on transition **into** `approved` only |
| `set_activated_at_on_approval` | `listings` | BEFORE UPDATE | Restarts the 30-day window on first approval |

> **`fn_listing_notify` guard.** It returns early if `NEW.status <> 'approved'`,
> and also if `TG_OP = 'UPDATE' AND OLD.status = 'approved'`. Combined with the
> `UPDATE OF status` column list, a plain edit or renewal of an already-approved
> listing does **not** re-notify. A flip to `rejected` and back to `approved`
> *does*.

### 11.2 Grocery ordering

| RPC | Signature | Granted | Purpose |
| --- | --- | --- | --- |
| `grocery_place_order` | `(p_store_id bigint, p_order_type text, p_customer_name text, p_customer_phone text, p_address text, p_landmark text, p_lat double precision, p_lng double precision, p_instructions text, p_payment_method text, p_items jsonb)` | `authenticated` | Validate, price, insert the order and its lines |
| `grocery_confirm_online_payment` | `(p_order_id bigint, p_payment_id text, p_signature text)` | **`service_role` only** | Stamps `paid` and releases the order to the store. Idempotent |
| `grocery_customer_edit` | `(p_order_id bigint, p_items jsonb, p_address text, p_landmark text, p_lat double precision, p_lng double precision, p_instructions text)` | `authenticated` | Rebuilds the lines of an order still in `PENDING_STORE_APPROVAL` |
| `grocery_customer_cancel` | `(p_order_id bigint)` | `authenticated` | Cancels from `AWAITING_PAYMENT`, `PENDING_STORE_APPROVAL` or `WAITING_FOR_CUSTOMER_CONFIRMATION` |
| `grocery_customer_confirm` | `(p_order_id bigint, p_accept boolean)` | `authenticated` | Accept or reject the store's substitutions, with repricing |
| `grocery_review_items` | `(p_order_id bigint, p_items jsonb)` | `authenticated` | Store marks each line available / unavailable / propose a replacement |
| `grocery_advance_status` | `(p_order_id bigint, p_action text, p_note text, p_delivery_name text, p_delivery_phone text)` | `authenticated` | Thin logging wrapper; delegates to `grocery_advance_status_core` |
| `grocery_advance_status_core` | same signature | `authenticated` | **The authoritative transition table** |
| `grocery_support_request` | `(p_order_id bigint, p_issue_type text, p_message text)` | `authenticated` | Raises a ticket. Returns the new id |
| `admin_create_store` | `(p_name text, p_location, p_phone, p_description, p_image_url, p_operating_status, p_next_open_time, p_delivery_available boolean, p_delivery_info, p_delivery_window, p_service_radius_km numeric, p_minimum_order_value numeric)` | `authenticated` | Admin store creation. Returns `{store_id, name}` |

**Internal helpers (no EXECUTE grant — callable only from other functions)**

| Function | Signature | Purpose |
| --- | --- | --- |
| `grocery_distance_km` | `(lat1, lng1, lat2, lng2 double precision)` | Haversine, `IMMUTABLE`, clamped `acos` argument |
| `grocery_record_history` | `(p_order_id bigint, p_from text, p_to text, p_role text, p_note text, p_changed_by uuid)` | Appends an audit row |
| `grocery_notify` | `(p_type text, p_recipient uuid, p_order_id bigint, p_title text, p_body text)` | Inserts an in-app `notifications` row **and** calls `grocery_push`, both wrapped in `EXCEPTION WHEN OTHERS` so a notification failure never fails the order |
| `grocery_push` | `(p_recipient uuid, p_order_id bigint, p_title text, p_body text, p_type text)` | Fire-and-forget `net.http_post` to `order-push-notify`. Never raises; logs to `grocery_push_log` |
| `grocery_staff_recipients` | `(p_order_id bigint)` | Store owner ∪ admin. **Dead code** — each RPC inlines the lookups |
| `fn_list_request_notify` | trigger | `NEW_LIST` to owner+admin; `LIST_FEEDBACK` to the customer |
| `fn_sync_grocery_catalog` | trigger | Upserts `grocery_catalog_items` on product writes |
| `fn_grocery_order_item_mrp` | trigger | `BEFORE INSERT` — snapshots `mrp_at_order` / `replacement_mrp` |

#### `grocery_place_order` — validation order

1. `auth.uid() IS NULL` → `LOGIN_REQUIRED`
2. Missing store, or `p_items` NULL / empty → `INVALID_ORDER`
3. Store row missing → `STORE_NOT_FOUND`
4. `operating_status IN ('closed','temporarily_unavailable')` → `STORE_CLOSED`
5. `delivery_available IS FALSE` → `DELIVERY_UNAVAILABLE`
6. **Geofence** — *only if* store lat/lng **and** customer lat/lng are all
   non-null. `grocery_distance_km(...) > COALESCE(radius, 5)` →
   `OUTSIDE_SERVICE_AREA`. Radius comes from `grocery_config.service_radius_km`
   (**not** the per-store column). Missing customer coordinates bypass the gate
   entirely.
7. **Line items** — `p_items` is
   `[{"product_id":<bigint>,"qty":<int>}]`. Per element, silently **skipped**
   (not an error): `qty < 1`; the product does not belong to `p_store_id`; the
   product is `is_available IS NOT TRUE` or `is_hidden IS TRUE`.
8. `subtotal == 0` → delete the shell order, raise `NO_ORDERABLE_ITEMS`
9. **Minimum order** — `COALESCE(minimum_order_value, 0) > 0 AND subtotal <
   minimum_order_value` → delete the order, raise `MINIMUM_ORDER_NOT_MET`
10. **Pricing** — `subtotal >= 2000 → delivery 100, else 50`;
    `total = subtotal + delivery`
11. Post-insert: `order_no`, the first history row (`NULL → initial_status`, role
    `customer`, note `'Order placed'`), and an `ORDER_RECEIVED` notification to
    the customer
12. **Store + admin `NEW_ORDER` notification only when the payment method is NOT
    `online`.** An online order is invisible to the store until payment succeeds.

**Initial status**

| `p_payment_method` | `status` |
| --- | --- |
| `online` | `AWAITING_PAYMENT` |
| anything else (default `cod`) | `PENDING_STORE_APPROVAL` |

`payment_status` is always inserted as `pending`.

**Return:** `{ order_id, order_no, total, subtotal, delivery_charge }`

**Input-shape rule.** Prices are **never** taken from the client. `price_at_order`
is read from `grocery_products` inside the function.

### 11.3 Grocery administration

| RPC | Signature | Returns | Granted | Purpose |
| --- | --- | --- | --- | --- |
| `admin_store_vendors` | `()` | `TABLE(store_id bigint, store_name text, store_location text, owner_name text, owner_phone text)` | `authenticated`, `service_role` | All stores with owner details. `LEFT JOIN profiles` so unassigned stores appear. Returns **0 rows** for non-admins rather than raising |
| `admin_search_users` | `(p_query text)` | `TABLE(id uuid, name text, phone text, email text)` | `authenticated`, `service_role` | Phone prefix or name substring, `LIMIT 30`. Never matches email (it is synthetic) |
| `admin_assign_store_owner` | `(p_store_id bigint, p_owner_id uuid)` | `void` | `authenticated`, `service_role` | Assign or clear a vendor. Validates the id first. `NULL` = unassign |

`admin_assign_store_owner` raises `42501 Not authorised`, `P0002 Store not found`
or `P0002 User not found` — generic on purpose, so an admin-only function does not
confirm which user ids exist.

### 11.4 Events and ticketing

| RPC | Signature | Returns | Granted | Purpose |
| --- | --- | --- | --- | --- |
| `event_is_admin` | `()` | `boolean` | `authenticated`, `service_role` | `auth.uid() IS NOT NULL AND (is_admin() OR jwt email = admin)` |
| `event_upsert_event` | 17 args (`p_event_id uuid, p_event_code, p_event_name, p_event_type, p_banner_image, p_description, p_venue_name, p_venue_address, p_location text, p_event_date date, p_start_time time, p_end_time time, p_organizer_name, p_organizer_contact, p_status text, p_featured_on_home boolean, p_max_tickets_per_order int`) | `jsonb` | `authenticated` | Insert (`p_event_id IS NULL`) or update |
| `event_set_event_status` | `(p_event_id uuid, p_status text)` | `jsonb` | `authenticated` | Whitelist: `draft, active, inactive, completed, cancelled` |
| `event_delete_event` | `(p_event_id uuid)` | `boolean` | `authenticated` | Blocked by `EVENT_HAS_BOOKINGS` |
| `event_upsert_ticket_type` | `(p_ticket_type_id uuid, p_event_id uuid, p_name text, p_description text, p_price numeric, p_age_rule text, p_total_quantity int, p_max_per_order int, p_active boolean, p_sort_order int)` | `jsonb` | `authenticated` | Insert or update. **Never writes `sold_quantity`** |
| `event_set_ticket_type_status` | `(p_ticket_type_id uuid, p_active boolean)` | `jsonb` | `authenticated` | Activate / deactivate a tier |
| `event_delete_ticket_type` | `(p_ticket_type_id uuid)` | `boolean` | `authenticated` | Blocked by `TICKET_TYPE_HAS_SOLD` |
| `event_save_payment_settings` | 9 args | `jsonb` | `authenticated` | `ON CONFLICT (event_id)`. **Ignores the manual-payment arguments** |
| `event_create_booking` | `(p_event_id uuid, p_customer_name text, p_mobile text, p_email text, p_payment_method text, p_items jsonb)` | `jsonb` | `authenticated` | **Atomic booking + inventory reservation + ticket issuance** |
| `event_submit_payment` | `(p_booking_id uuid, p_payment_ref text)` | `jsonb` | `authenticated` | Legacy manual-evidence path. `pending → submitted` |
| `event_confirm_booking` | `(p_booking_id uuid, p_verify_payment boolean, p_confirm boolean)` | `jsonb` | `authenticated` | Two orthogonal admin transitions |
| `event_cancel_booking` | `(p_booking_id uuid)` | `jsonb` | `authenticated` | Cancels and **frees inventory** |
| `event_refund_booking` | `(p_booking_id uuid)` | `jsonb` | `authenticated` | Refunds and frees inventory **exactly once** |
| `event_ticket_json` | `(p_ticket_id uuid)` | `jsonb` | `authenticated` | Flat ticket fields plus nested `events`, `ticket_types`, `bookings` |
| `event_lookup_qr` | `(p_qr_value text, p_event_id uuid)` | `jsonb` | `authenticated` | Read-only classification. **Writes a scan log on every call, including misses** |
| `event_mark_ticket_used` | `(p_ticket_id uuid)` | `jsonb` | `authenticated` | Atomic redemption, double-scan safe |
| `event_admin_dashboard_stats` | `()` | `jsonb` | `authenticated` | events, active_events, bookings, pending/confirmed, today, tickets_sold, tickets_used, revenue |
| `event_admin_reports` | `(p_event_id uuid, p_from date, p_to date)` | `jsonb` | `authenticated` | `overview`, `per_event`, `per_ticket_type`, `per_date` |
| `event_gateway_register_order` | `(p_booking_id uuid, p_order_id text)` | `jsonb` | **`service_role` only** | Stamps the Razorpay order id |
| `event_gateway_confirm` | `(p_booking_id uuid, p_order_id text, p_payment_id text, p_signature text, p_amount numeric)` | `jsonb` | **`service_role` only** | Confirms the booking and verifies payment in one atomic step |
| `event_random_code` | `()` | `text` | (internal) | 6 chars from `ABCDEFGHJKLMNPQRSTUVWXYZ0123456789` |
| `event_set_updated_at` | trigger | — | — | `NEW.updated_at := now()` |

**`event_gateway_confirm` and `event_gateway_register_order` use a hard lock-down
pattern:**

```sql
REVOKE ALL ON FUNCTION … FROM PUBLIC;
REVOKE ALL ON FUNCTION … FROM anon;
REVOKE ALL ON FUNCTION … FROM authenticated;
REVOKE ALL ON FUNCTION … FROM service_role;   -- clears any prior grant
GRANT  EXECUTE ON FUNCTION … TO service_role;
```

They have **no `event_is_admin()` check inside** — authorisation is purely at the
grant layer, and only a service-role Edge Function can call them.

> **`p_amount` is declared but never used** in `event_gateway_confirm`. Amount
> integrity is the Edge Function's responsibility: it reads `booking.total_amount`
> and never accepts a client amount. The DB instead relies on the
> `payment_status = 'pending'` one-shot gate and the `gateway_order_id` binding
> check.

### 11.5 Internal helper functions (complete)

| Function | Signature | Notes |
| --- | --- | --- |
| `is_admin` | `() → boolean` | `EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = auth.uid() AND p.role = 'admin')`. `SECURITY DEFINER` + `search_path = ''` |
| `event_is_admin` | `() → boolean` | `auth.uid() IS NOT NULL AND (is_admin() OR jwt->>'email' = admin)` |
| `event_set_updated_at` | `() → trigger` | Stamps `updated_at` |
| `event_random_code` | `() → text` | Ticket-number randomiser |
| `handle_new_user` | `() → trigger` | Provisions `user_profiles` |
| `trg_refresh_listing_rating` | `() → trigger` | Rating aggregate, never throws |
| `fn_listing_notify` | `() → trigger` | `NEW_LISTING` notification on approval |
| `set_activated_at_on_approval` | `() → trigger` | Restarts the 30-day window |
| `fn_list_request_notify` | `() → trigger` | `NEW_LIST` / `LIST_FEEDBACK` |
| `fn_sync_grocery_catalog` | `() → trigger` | Upserts `grocery_catalog_items` |
| `fn_grocery_order_item_mrp` | `() → trigger` | `BEFORE INSERT` MRP snapshot |
| `grocery_notify` | `(p_type, p_recipient, p_order_id, p_title, p_body)` | In-app + push fan-out |
| `grocery_push` | `(p_recipient, p_order_id, p_title, p_body, p_type)` | `net.http_post`, never raises |
| `grocery_record_history` | `(p_order_id, p_from, p_to, p_role, p_note, p_changed_by)` | Audit append |
| `grocery_distance_km` | `(lat1, lng1, lat2, lng2)` | Haversine |
| `grocery_staff_recipients` | `(p_order_id) → TABLE(uid uuid)` | Dead code |
| `grocery_advance_status_core` | 5 args | The transition table |
| `fn_grocery_norm_name` | `(text) → text` | Price-list matcher: upper/btrim, strip `B1G1`, normalise `&`, strip a trailing pack token, squeeze spaces |
| `fn_grocery_norm_pack` | `(text) → text` | Normalise a pack token: `GMS?→G`, `KGS?→KG`, `N(PADS\|PKTS?)→N PC`, `PCS→PC` |
| `fn_grocery_core_pack` | `(text) → text` | `fn_grocery_norm_pack` after removing `B1G1`, an `N+M ` wrapper and a doubled quantity |
| `fn_grocery_match_name` | `(text) → text` | `fn_grocery_norm_name` with `POW`/`PWD` → `POWDER` |

---

## 12. Grocery order state machine

### 12.1 Staff transitions — `grocery_advance_status_core`

**Who may call:** the `store_owner_id` of **that specific order's store**, or an
admin. Never the customer, never another store's owner, never the service role
(`auth.uid()` and `auth.jwt()` are NULL for service-role calls).

**Authorisation expression**

```sql
v_store.store_owner_id = auth.uid()
OR auth.jwt() ->> 'is_admin' = 'true'
OR auth.jwt() ->> 'email' = '7398500509@onedistrict.app'
```

`v_role` = `'admin'` for admin claims, otherwise `'store'`.

| `p_action` | Allowed from | → `to` | Side effects | Customer notified |
| --- | --- | --- | --- | --- |
| `accept` | `PENDING_STORE_APPROVAL` | `STORE_ACCEPTED` | history | `ORDER_ACCEPTED` |
| `reject` | `PENDING_STORE_APPROVAL` | `STORE_REJECTED` | history | `ORDER_REJECTED` |
| `start_preparing` | `STORE_ACCEPTED` | `PREPARING` | history | `ORDER_PREPARING` |
| `mark_packed` | `PREPARING` | `PACKED` | history | `ORDER_PACKED` |
| `out_for_delivery` | `PACKED` | `OUT_FOR_DELIVERY` | upsert `grocery_delivery_details`: name, phone, `dispatched_at = now()`, and **reset** `failed_at = NULL`, `failure_reason = ''`, `delivered_at = NULL` | `ORDER_OUT_FOR_DELIVERY` |
| `delivered` | `OUT_FOR_DELIVERY` | `DELIVERED` | upsert `delivered_at = now()` | `ORDER_DELIVERED` |
| `delivery_failed` | `OUT_FOR_DELIVERY` **or** `PACKED` | `DELIVERY_FAILED` | upsert `failed_at = now()`, `failure_reason = p_note` | `DELIVERY_FAILED` |
| `add_delay` | **any** | unchanged | `delay_reason = p_note`; history `from → from` | `ORDER_DELAYED` (+ admin) |
| anything else | — | — | `UNKNOWN_ACTION` | — |

- Order missing → `ORDER_NOT_FOUND`. Any guard failure → `INVALID_TRANSITION`.
- `p_note = ''` falls back to a canned per-action history note (`'Order accepted
  by store'`, `'Preparation started'`, `'Order out for delivery'`, …).
- The status write happens **after** the `CASE`, only `IF v_to <> v_from`.
- **Store owner and admin are notified for all 7 status-changing actions**, with
  title `'Order ' || replace(v_to,'_',' ')` and body `'Order is now … .'`.
  `add_delay` notifies the customer and the admin only.
- **Return:** `{ order_id, from, to }`

### 12.2 Customer transitions

| RPC | From | To | Notes |
| --- | --- | --- | --- |
| `grocery_customer_edit` | `PENDING_STORE_APPROVAL` | `PENDING_STORE_APPROVAL` | Own order only. Otherwise `ORDER_LOCKED`. Destructive rebuild: `DELETE` the lines, re-insert. Address fields use `COALESCE(new, old)`. Keeps the **existing** delivery charge — does not re-apply the tier or the minimum order |
| `grocery_customer_cancel` | `AWAITING_PAYMENT`, `PENDING_STORE_APPROVAL`, `WAITING_FOR_CUSTOMER_CONFIRMATION` | `CUSTOMER_CANCELLED` | Own order only. **Never refunds and never touches `payment_status`** — an order cancelled after payment stays `paid` |
| `grocery_customer_confirm(accept = false)` | `WAITING_FOR_CUSTOMER_CONFIRMATION` | `CUSTOMER_CANCELLED` | |
| `grocery_customer_confirm(accept = true)` | `WAITING_FOR_CUSTOMER_CONFIRMATION` | `STORE_ACCEPTED` | Reprices. See below |
| `grocery_place_order` | — | `AWAITING_PAYMENT` or `PENDING_STORE_APPROVAL` | Initial state |
| `grocery_confirm_online_payment` | `AWAITING_PAYMENT` | `PENDING_STORE_APPROVAL` | Service role only, idempotent |

**Repricing on accept**

```
new_subtotal =
      Σ  replacement_price × COALESCE(replacement_qty, qty)   for 'replacement_proposed'
    + Σ  price_at_order × qty                                for 'available'
    + 0                                                      for 'unavailable' / 'removed'

total = new_subtotal + delivery_charge
```

Unavailable and removed lines are **kept on the record** (for the receipt) but
contribute nothing.

### 12.3 Payment sub-state machine

```
payment_method = 'cod'                          payment_method = 'online'
        │                                                 │
  status = PENDING_STORE_APPROVAL                  status = AWAITING_PAYMENT
  payment_status = 'pending'                              │
        │                                    grocery_confirm_online_payment (service role)
        │                                        (idempotent: paid → return early)
        │                                                 │
        │                                    status = PENDING_STORE_APPROVAL
        │                                    payment_status = 'paid'
        ▼                                                 ▼
  store sees it immediately              store is notified only now
```

`gateway_order_id`, `gateway_payment_id` and `gateway_signature` are stamped
using `COALESCE(new, old)`. A verification failure never mutates the order.

### 12.4 Notification fan-out per transition

| `notification_type` | Recipient | Trigger |
| --- | --- | --- |
| `ORDER_RECEIVED` | customer | Order placed |
| `NEW_ORDER` | store owner + admin | COD order placed, **or** online payment confirmed |
| `ORDER_UPDATED` | customer | Customer edited; or all items confirmed available |
| `ORDER_CANCELLED` | store owner + admin | Any cancellation path |
| `ORDER_ACCEPTED` / `ORDER_REJECTED` | customer | `accept` / `reject` |
| `ORDER_PREPARING` | customer | `start_preparing` |
| `ORDER_PACKED` | customer | `mark_packed` |
| `ORDER_OUT_FOR_DELIVERY` | customer | `out_for_delivery` |
| `ORDER_DELIVERED` | customer | `delivered` |
| `DELIVERY_FAILED` | customer | `delivery_failed` |
| `ORDER_DELAYED` | customer + admin | `add_delay` |
| `ITEM_UNAVAILABLE` | customer | Store marked an item unavailable |
| `CUSTOMER_CONFIRMATION_REQUIRED` | store owner | Same |
| `SUPPORT_REQUESTED` | store owner + admin | Support ticket raised |
| `NEW_LIST` / `LIST_FEEDBACK` | store owner + admin / customer | Shopping list lifecycle |

> Every status change also notifies the **store owner and admin** with a
> neutral `'Order <STATE>'` / `'Order is now <state>.'` message, so the store's
> own notification list stays in sync.

### 12.5 Diagnostic wrapper

`grocery_advance_status` wraps the core function to log every call:

```sql
INSERT INTO grocery_push_log (recipient, order_id, action, result, error)
VALUES (uid, order_id, 'advance:'||action, 'attempt',
        'uid=… email=… is_admin=… order_status=…');

-- then
RETURN grocery_advance_status_core(...);

EXCEPTION WHEN OTHERS THEN
  INSERT INTO grocery_push_log (…, result, error) VALUES (…, 'error', SQLERRM || ' [' || SQLSTATE || ']');
  RAISE;
```

This is how a "the store button does nothing" bug is diagnosed in production:
query `grocery_push_log` for `action LIKE 'advance:%'`.

### 12.6 Item availability domain

`grocery_order_items.availability` ∈ `available` | `unavailable` |
`replacement_proposed` | `replaced` | `removed`.

### 12.7 State machine gaps (documented, not to be reproduced blindly)

| Gap | Consequence |
| --- | --- |
| `DELIVERED`, `STORE_REJECTED`, `CUSTOMER_CANCELLED`, `DELIVERY_FAILED` are terminal | No retry / redeliver action exists |
| `delivery_failed` is legal from `PACKED` as well as `OUT_FOR_DELIVERY` | An order can be failed **before dispatch was ever recorded** |
| `add_delay` has no from-state guard | Replayable indefinitely; the history accumulates `from → from` rows |
| `WAITING_FOR_CUSTOMER_CONFIRMATION` has no staff action | It can only be left by `grocery_customer_confirm` or `grocery_customer_cancel` |
| `AWAITING_PAYMENT` is staff-invisible | Staff reach it only via `add_delay` |
| `payment_status = 'failed'` is never written by any function | A failed payment is indistinguishable from a pending one server-side |
| `grocery_customer_cancel` never refunds | A paid-then-cancelled order keeps `payment_status = 'paid'` |
| No cron closes a stale order | An abandoned `AWAITING_PAYMENT` order lives forever |

---

## 13. Events and ticketing state machines

### 13.1 Booking

```
event_create_booking
        │
        ▼
payment_status = 'pending'      booking_status = 'pending'
tickets: 'active'               event_ticket_types.sold_quantity RESERVED
        │
        ├── event_submit_payment ──────────▶ payment_status = 'submitted'
        │                                     (legacy manual-evidence path)
        │
        ├── event_confirm_booking(verify=T, confirm=F) ──▶ 'verified'
        ├── event_confirm_booking(verify=F, confirm=T) ──▶ booking_status = 'confirmed'
        │
        ├── event_gateway_confirm (Razorpay, service role, ONE SHOT)
        │       └──────────────────────────────────────▶ 'verified' + 'confirmed'
        │                                                  (single atomic step)
        │
        ├── event_cancel_booking ──────────────────────▶ booking_status = 'cancelled'
        │       tickets → 'cancelled'                    (payment_status UNCHANGED)
        │       inventory released
        │
        └── event_refund_booking ──────────────────────▶ payment_status = 'refunded'
                tickets → 'refunded'                     booking_status = 'cancelled'
                booking_status = 'cancelled'              inventory released once
                inventory released
```

`completed` is a valid `booking_status` value but **no RPC ever writes it**.

### 13.2 Ticket

```
                 event_mark_ticket_used
   ┌────────┐  ────────────────────────▶  ┌────────┐
   │ active │                            │  used  │   (terminal)
   └────────┘                            └────────┘
        │  ▲
        │  └── event_cancel_booking
        ├──────────────▶ ┌───────────┐
        │               │ cancelled │
        │               └───────────┘
        │                      │
        └──────────────────────┴──▶ ┌──────────┐
                       event_refund_booking  │ refunded │  (terminal)
                                      └──────────┘
```

There is no path back to `active`. Redemption additionally requires
`booking_status = 'confirmed'`.

### 13.3 Inventory accounting — released exactly once

| Path | Rows counted | Effect |
| --- | --- | --- |
| `event_create_booking` | newly created `active` tickets | `sold_quantity += qty` |
| `event_cancel_booking` | **all `cancelled`** tickets of the booking | `sold_quantity = GREATEST(sold_quantity - cnt, 0)` |
| `event_refund_booking` | only tickets **still `active`** at that moment | `sold_quantity = GREATEST(sold_quantity - cnt, 0)` |

`event_refund_booking` deliberately counts only `active` tickets, because
cancelled tickets have already released their inventory — that is what makes a
cancel-then-refund sequence release exactly once. The `GREATEST(…, 0)` floor makes
a double release harmless rather than negative.

### 13.4 Event

```
draft ──publish──▶ active ──▶ completed | cancelled | inactive
                       │
                       └── (event_date < CURRENT_DATE blocks new bookings)
```

`event_delete_event` is blocked by `EVENT_HAS_BOOKINGS`; `event_delete_ticket_type`
by `TICKET_TYPE_HAS_SOLD`. Both are hard blocks, not warnings.

---

## 14. Edge Functions

Seven Deno (TypeScript) functions in `supabase/functions/<name>/index.ts`. There
is **no `supabase/config.toml`**, so nothing about verify-JWT, CORS or timeouts is
declared in the repository — every function handles CORS by hand and is deployed
explicitly.

### 14.1 The shared shape

Every function follows the same skeleton, deliberately:

```
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.39.0";
import { serve } from "https://deno.land/std@0.177.0/http/server.ts";

corsHeaders = { "Access-Control-Allow-Origin": "*",
                "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
                "Access-Control-Allow-Methods": "POST, OPTIONS" }

json(data, status) => Response(JSON.stringify(data), { status, cors + application/json })
```

- Pinned remote imports, no import map, no `deno.json`.
- `OPTIONS` → `200 "ok"` before any work. Required: the Flutter web app is
  cross-origin to `<project-ref>.supabase.co`.
- `POST` only, by convention. **No function rejects a non-`POST`, non-`OPTIONS`
  method** — they fall through to the handler. See §20.8.
- The three FCM functions duplicate ~50 lines of Google service-account
  JWT-signing code (`base64Url`, `enc`, `signRsa256`, `getFcmAccessToken`)
  because there is **no `_shared/` directory**. A rebuild MUST extract it; the
  duplication is a known defect, not a pattern.
- Errors are always `{ "error": "…" }`. Two functions additionally return the raw
  exception message on an unexpected throw, which leaks internal text to the
  client — see §20.8.

### 14.2 Two client identities per function

| Client | Key | RLS | Used for |
| --- | --- | --- | --- |
| `superuser` | `SUPABASE_SERVICE_ROLE_KEY` | bypasses all RLS | writes, RPCs the caller may not call, lookup by gateway id |
| `userClient` | `SUPABASE_ANON_KEY` + `Authorization: Bearer <caller jwt>` | **applies** | reading the caller's own order / booking |

**The ownership check is delegated to RLS, not reimplemented.** `userClient` reads
`grocery_orders` / `bookings` with the caller's own token; if RLS returns no row
the function answers `404`. The explicit `customer_id !== user.id → 403` and
`user_id` checks that remain are belt-and-braces, not the primary gate.

### 14.3 Function inventory

| Function | Triggered by | Requires JWT | Service role | External HTTP |
| --- | --- | --- | --- | --- |
| `razorpay-create-order` | `PaymentScreen` (events) | yes, 401 | stamps `gateway_order_id` | Razorpay `POST /v1/orders` |
| `razorpay-verify` | `PaymentScreen` result (events) | yes, 401 | `event_gateway_confirm` | none |
| `grocery-create-order` | `CheckoutScreen` (grocery) | yes, 401 | stamps `gateway_order_id` | Razorpay `POST /v1/orders` |
| `grocery-verify` | Razorpay callback (grocery) | yes, 401 | `grocery_confirm_online_payment` | none |
| `send-notification` | admin `NotificationCenterScreen` | yes, 401 **and** admin 403 | reads `device_tokens` | FCM v1 `messages:send` |
| `order-push-notify` | `grocery_push()` in Postgres via `pg_net` | optional (see below) | reads `device_tokens` | FCM v1 `messages:send` |
| `auto-push-notifications` | `pg_cron` via `pg_net`; admin manual | optional (see below) | reads pool + tokens, writes log | FCM v1 `messages:send` |

### 14.4 `razorpay-create-order` — event payment intent

| | |
| --- | --- |
| Path | `POST /functions/v1/razorpay-create-order` |
| Body | `{ booking_id: uuid }` |
| Deploy | `supabase functions deploy razorpay-create-order --no-verify-jwt` |

Sequence: credential pre-check → bearer token → `userClient.auth.getUser(token)`
→ read the booking through `userClient` (RLS) → three state gates → read
`event_payment_settings` through `userClient` → compute the amount → create the
Razorpay order → stamp via RPC.

| Gate | Failure response |
| --- | --- |
| `RAZORPAY_KEY_ID` or `RAZORPAY_KEY_SECRET` empty | 500 `RAZORPAY_CREDENTIALS_NOT_CONFIGURED` |
| No / invalid bearer token | 401 `LOGIN_REQUIRED` |
| Missing `booking_id` | 400 `BOOKING_REQUIRED` |
| Booking not visible to the caller | 404 `BOOKING_NOT_FOUND` |
| `payment_method <> 'gateway'` | 400 `INVALID_PAYMENT_METHOD` |
| `payment_status <> 'pending'` | 400 `INVALID_PAYMENT_STATUS:<value>` |
| `booking_status <> 'pending'` | 400 `INVALID_BOOKING_STATUS:<value>` |
| `gateway_enabled !== true` or `gateway_provider <> 'razorpay'` | 400 `GATEWAY_NOT_ENABLED` |
| `round(total_amount*100)` not finite or `<= 0` | 400 `INVALID_AMOUNT` |
| Razorpay non-2xx or no `id` | 502 `RAZORPAY_ORDER_FAILED` |
| RPC stamp failed | 500 `ORDER_STAMP_FAILED` |

Razorpay request: `amount` in paise, `currency: "INR"`, `receipt` =
`booking_no[0..40]`, `notes: { booking_id, app: "onedistrict" }`, authenticated
with `Authorization: Basic base64(keyId:keySecret)`.

**Success body**

```json
{ "order_id": "order_…", "amount_paise": 169900,
  "currency": "INR", "booking_id": "…" }
```

**P5 compliance.** The amount is `Number(booking.total_amount) * 100` read from
the row the caller is allowed to read. The client never sends an amount; a
tampered client amount is not even a parameter.

### 14.5 `razorpay-verify` — the event payment security boundary

| | |
| --- | --- |
| Path | `POST /functions/v1/razorpay-verify` |
| Body | `{ booking_id, razorpay_order_id, razorpay_payment_id, razorpay_signature }` |
| Deploy | `supabase functions deploy razorpay-verify --no-verify-jwt` |

```
expected = HMAC-SHA256( razorpay_order_id + "|" + razorpay_payment_id,
                        RAZORPAY_KEY_SECRET )        hex, lowercase
safeEqual( signature.toLowerCase(), expected )  ── false → 401 SIGNATURE_MISMATCH
```

`safeEqual` is a **constant-time** comparison (length check, then an
`|=`-accumulated `charCodeAt` XOR). This is the correct implementation and is
the reference for the two grocery functions — which do **not** copy it. See
§20.8.

The **binding check** runs before the signature check: if
`booking.gateway_order_id` is set and differs from the submitted
`razorpay_order_id`, the call is rejected with 400 `ORDER_MISMATCH`. That
prevents attaching a valid payment from one booking to another.

`RAZORPAY_KEY_SECRET` is the only credential this function needs (no key id).

**Success body**

```json
{ "ok": true, "booking_id": "…", "booking_status": "confirmed",
  "payment_status": "verified", "razorpay": { …event_gateway_confirm result… } }
```

Because `event_gateway_confirm` requires `payment_status = 'pending'`, this is a
**one-shot**: a replay reaches the RPC, which raises `INVALID_PAYMENT_STATUS`,
and the function answers 500 `CONFIRM_FAILED`.

### 14.6 `grocery-create-order` — grocery payment intent

Identical structure to §14.4 with grocery names.

| Gate | Failure response |
| --- | --- |
| Razorpay credentials empty | 500 `RAZORPAY_CREDENTIALS_NOT_CONFIGURED` |
| No / invalid bearer token | 401 `LOGIN_REQUIRED` |
| Missing `order_id` | 400 `ORDER_REQUIRED` |
| Order not visible to the caller | 404 `ORDER_NOT_FOUND` |
| `customer_id !== user.id` | 403 `FORBIDDEN` |
| `payment_method <> 'online'` | 400 `NOT_ONLINE_ORDER` |
| `payment_status <> 'pending'` | 400 `ALREADY_PROCESSED` |
| Amount invalid | 400 `INVALID_AMOUNT` |
| Razorpay non-2xx | 502 `RAZORPAY_ORDER_FAILED` |
| Stamp failed | 500 `ORDER_STAMP_FAILED` |

Notes:
- `receipt` = `order_no[0..40]`; `notes.grocery_order_id`.
- The order is stamped with a **direct `superuser` UPDATE**, not an RPC. There is
  no `grocery_register_order` function. The write is idempotent and the target
  row was already proven to belong to the caller.
- The read that proves ownership uses `userClient`, so RLS is the real gate; the
  `FORBIDDEN` branch is only reachable if RLS ever leaks.

**Success body**

```json
{ "order_id": "order_…", "amount_paise": 52500, "currency": "INR",
  "grocery_order_id": 41 }
```

### 14.7 `grocery-verify` — grocery payment confirmation

| | |
| --- | --- |
| Path | `POST /functions/v1/grocery-verify` |
| Body | `{ razorpay_order_id, razorpay_payment_id, razorpay_signature }` |
| Deploy | `supabase functions deploy grocery-verify --no-verify-jwt` |

**Lookup is by `gateway_order_id`, not by an id the client sends.** The order is
found with `superuser.from('grocery_orders').eq('gateway_order_id', …)`, which
is why the `grocery-create-order` stamp is load-bearing, not cosmetic.

```
1. missing one of the three fields → 400 MISSING_PARAMS
2. HMAC-SHA256(order_id + "|" + payment_id, keySecret) !== signature
                                       → 400 SIGNATURE_MISMATCH
3. no order with that gateway_order_id → 404 ORDER_NOT_FOUND
4. order.customer_id !== user.id      → 403 FORBIDDEN
5. payment_status === 'paid'          → 200 { ok: true, payment_status: 'paid' }  (idempotent)
6. rpc('grocery_confirm_online_payment', …) → 500 PAYMENT_UPDATE_FAILED on error
```

**Idempotency lives in two places** — step 5 in the function and
`payment_status = 'paid' → return early` inside
`grocery_confirm_online_payment`. Either alone would be sufficient; both are
present.

**Signature compare is a plain `!==`** on lowercase hex, not
`safeEqual`. Functionally correct (Razorpay signatures are unguessable and the
endpoint is authenticated), but it is a timing side-channel and it is
inconsistent with `razorpay-verify`. See §20.8.

### 14.8 `send-notification` — admin broadcast

The **only** function with a strict, complete authorisation path:

```
no bearer token                                → 401 "Unauthorized: missing bearer token"
getUser(token) fails                           → 401 "Unauthorized: invalid token"
not (app_metadata.is_admin || user_metadata.is_admin
     || email === '7398500509@onedistrict.app') → 403 "Forbidden: admin only"
no title                                        → 400 "title is required"
FCM_SERVICE_ACCOUNT unset                      → 500 "FCM_SERVICE_ACCOUNT env var not set"
```

Then: `SELECT token FROM device_tokens` (service role, **all** tokens) → FCM v1
send per token → `{ total, results: [{ ok, status }] }`.

> **The admin test here reads `user_metadata`.** `user_metadata` is
> self-writable via `supabase.auth.updateUser()`, so a user can set
> `is_admin: true` on their own account and become a broadcast sender. Migration
> `030` removed exactly this pattern from six SQL functions; the same fix has
> **not** been applied to any Edge Function. See §20.9 — this is the highest
> severity item in the backlog.

The client's `NotificationCenterScreen` inserts the in-app `notifications` row
itself and then calls this function; the two are not transactional, so a failed
push can leave an in-app row with no push.

### 14.9 `order-push-notify` — targeted order push

| | |
| --- | --- |
| Body | `{ user_id?, user_ids?, title, body, data? }` |
| Caller | `grocery_push()` inside Postgres, via `net.http_post` |

**Authorisation is optional, and that is deliberate.** pg_cron/pg_net calls
arrive with no bearer token, so:

- **Token present** → verified; must be admin, else 401 / 403.
- **No token** → **allowed**. The function cannot distinguish "no token" from
  "an attacker with no token".

Recipients are normalised and length-checked: only `string` ids of exactly 36
characters are kept, from `user_ids[]` first, then `user_id`. So the effective
call surface is "send a push, with a chosen title and body, to any set of
well-formed uuids". FCM delivery still requires a matching `device_tokens` row,
which only the token owner can create. See §20.9.

Response: `{ recipients, recipients_with_tokens, sent, failed, results }`.
No FCM configuration → 500 with a human message.

### 14.10 `auto-push-notifications` — scheduled broadcast

Called by the `pg_cron` job in §10.6 eight times a day, or by an admin manually.

The auth block is effectively **open**, and the code says so:

```ts
} else {
  // Internal call from pg_cron — allow with service role key check
  const internalKey = req.headers.get("apikey") ?? "";
  const serviceKey   = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
  if (!serviceKey || internalKey !== serviceKey) {
    isInternal = false;
    // Allow anyway but log — pg_net sends the anon key by default
    isInternal = true;
  } else {
    isInternal = true;
  }
}
```

Every branch ends in `isInternal = true`, `isInternal` is never read again, and
the variable is otherwise dead. A `Token present` request is still admin-gated
(401 / 403), but a **request with no `Authorization` header reaches the full
broadcast path**. Since `auto_push_log` is written on every run, an unauthenticated
caller can both spam every registered device and pollute the delivery log. See
§20.9.

**Algorithm**

1. `SELECT id, title, body FROM notification_pool WHERE active = true`.
   Empty → `{ message: "No active messages in notification pool" }`.
2. `messages[Math.floor(Math.random() * messages.length)]` — uniform random,
   **not** weighted and **not** deduplicated against recent history. The same
   message can go out on all eight runs of a day.
3. `SELECT token FROM device_tokens` — all rows, all users. Empty → `{ message: "No device tokens registered", sent: 0 }`.
4. One FCM v1 call per token, `data: { type: "auto_push", pool_id }`.
5. `INSERT INTO auto_push_log (pool_message_id, title, body, sent_count, failed_count)`.
6. Response `{ message, sent, failed, total_tokens }`.

**No `is_admin()` write path, no per-user preference, no unsubscribe.** Every
registered device gets every run.

### 14.11 FCM v1 without the Admin SDK

All three notification functions authenticate to Google by hand:

```
1. Parse FCM_SERVICE_ACCOUNT (full service-account JSON, single line).
2. Build a JWT: header {alg:RS256,typ:JWT}, claims
   { iss: client_email,
     scope: "https://www.googleapis.com/auth/firebase.messaging",
     aud: token_uri, iat: now, exp: now + 3600 }
3. Sign with RSASSA-PKCS1-v1_5 / SHA-256 over the PKCS#8 private key,
   PEM headers stripped, base64url.
4. POST token_uri, form-encoded
   grant_type=urn:ietf:params:oauth:grant-type:jwt-bearer&assertion=<jwt>
   → { access_token }
5. POST https://fcm.googleapis.com/v1/projects/<project_id>/messages:send
   with `Authorization: Bearer <access_token>`.
```

A fresh access token is minted **per request** — no caching, so an 8×/day cron
plus per-order pushes means 8+ OAuth round trips a day. Harmless, wasteful.

The private key never leaves the function: it is read from the env var, imported
with `extractable = false`, and never logged. No function logs a secret, a
bearer token or the service-account JSON.

### 14.12 Function secrets

| Secret | Kind | Needed by |
| --- | --- | --- |
| `SUPABASE_URL` | publishable | all 7 |
| `SUPABASE_ANON_KEY` | publishable | all 7 (the `userClient`) |
| `SUPABASE_SERVICE_ROLE_KEY` | **server-only** | all 7 — bypasses RLS |
| `RAZORPAY_KEY_ID` | publishable | the 4 payment functions |
| `RAZORPAY_KEY_SECRET` | **server-only** | the 4 payment functions |
| `FCM_SERVICE_ACCOUNT` | **server-only** | the 3 notification functions |

`RAZORPAY_KEY_ID` is the one publishable value that also lives in `.env` and is
baked into the web bundle by `tool/build_web.ps1`. `SUPABASE_URL` and
`SUPABASE_ANON_KEY` are likewise publishable (Principle P5) and are in `.env`;
the functions still read them from their own env because they are separate
deployments.

```bash
supabase secrets set \
  RAZORPAY_KEY_SECRET=… \
  FCM_SERVICE_ACCOUNT="$(Get-Content fcm.json -Raw)"
supabase functions deploy <name> --no-verify-jwt
```

> `--no-verify-jwt` is required for the four payment functions and
> `order-push-notify`, because the platform JWT gate would reject the request
> before the handler can read the body. It also means **the function itself is
> the only authentication layer** — which is exactly why the four payment
> functions must verify the bearer token themselves, and why §20.9 matters.

---

## 15. Security model

### 15.1 The one-paragraph version

There is no application server. Supabase Postgres *is* the authorisation layer.
Every client request is either a PostgREST call constrained by Row Level
Security, or an RPC that re-checks authorisation inside a `SECURITY DEFINER`
function. The client is treated as hostile: it can suggest a price, a quantity
or a status, but never assert one. The three pillars are (1) `profiles.role` is
the only trustworthy admin source, (2) money is read from the row, not the
request, and (3) every `SECURITY DEFINER` function pins `search_path` and grants
`EXECUTE` to a named role only.

### 15.2 Admin is a database fact, not a claim

Two functions, and only two, decide "is this caller an admin":

```sql
-- public.is_admin()                       030, SECURITY DEFINER, search_path = ''
EXISTS (SELECT 1 FROM public.profiles p
        WHERE p.id = auth.uid() AND p.role = 'admin')

-- public.event_is_admin()                 030, SECURITY DEFINER, search_path = ''
(auth.uid() IS NOT NULL)
AND (public.is_admin()
     OR auth.jwt() ->> 'email' = '7398500509@onedistrict.app')
```

`is_admin` **must** be `SECURITY DEFINER`: `profiles` RLS hides the admin's own
row from a policy expression evaluated as the caller, which would make
`is_admin()` return false inside its own policy and lock the admin out.

**The email branch is safe, and the metadata branch is not.** `auth.jwt() ->>
'email'` is issued by GoTrue and is not user-writable. `user_metadata` **is** —
`supabase.auth.updateUser({ userMetadata: { is_admin: true } })` sets it. So:

| Source of truth | Forgeable? | Permitted |
| --- | --- | --- |
| `public.profiles.role` | no — column-level grants (§15.4) | **yes** |
| `auth.jwt() ->> 'email'` | no | **yes** |
| `app_metadata.is_admin` | no (needs service role) | tolerated in Edge Functions |
| `user_metadata.is_admin` | **yes** | **never** — removed from all SQL by `030` |
| `auth.jwt() ->> 'is_admin'` | no (top-level claim) | tolerated in `delete_review` only |

> `030_security_advisor_fix.sql` closed six `SECURITY DEFINER` functions and two
> RLS policies that authorised from `user_metadata`. Any *new* function MUST use
> `public.is_admin()` / `public.event_is_admin()`. The same fix has **not** been
> applied to `send-notification`, `order-push-notify` or
> `auto-push-notifications` (§14.8, §20.9).

**Client-side admin checks are cosmetic.** `userMetadata['is_admin'] == true ||
email == kAdminEmail` in `AuthProvider` / the notification listeners only decide
which tiles to draw. The server returns nothing for a non-admin regardless.

### 15.3 Row Level Security inventory

RLS is enabled table by table. Policies are **permissive** (OR-ed), so an extra
policy can only widen access — several migrations say so explicitly when adding
a "safety net".

#### Identity, platform and moderation

| Table | RLS | Policies |
| --- | --- | --- |
| `profiles` | yes, **dashboard** | SELECT scoped `TO authenticated` (not in migrations). Column grants in §15.4 |
| `user_profiles` | `001` | `Admins can read profiles` (SELECT, admin) — **no INSERT policy**; the `handle_new_user` trigger is `SECURITY DEFINER` and bypasses RLS |
| `user_sessions` | `001` | `Users can insert own sessions` (INSERT, `user_id = auth.uid()`); `Admins can read sessions` (SELECT, admin) |
| `device_tokens` | `001` | `Users can manage their own tokens` (**ALL**, `user_id = auth.uid()`); `Service role can read tokens` (SELECT) |
| `app_updates` | `003`, policy `030` | `Anyone can read active app updates` (SELECT, `active = true`); `Admins can manage app updates` (**ALL**, `TO authenticated`, `is_admin() OR admin email`) |
| `listing_reviews` | `001`, fixed `002` | `Anyone can read reviews` (SELECT, true); `Authenticated users can insert reviews` (INSERT, `authenticated`); `Users can update own reviews`; `Users can delete own reviews`; `Admins can delete reviews` |
| `home_sections` | `001` | `Public can view enabled home sections` (SELECT, `enabled = true`); `Admins can manage home sections` (ALL, admin) |
| `banners` | `001`/`009`/`021`, policy `030` | `Public can view active banners` (SELECT, `TO anon, authenticated`, `active = true`); `Admins can manage banners` (ALL, `TO authenticated`, `is_admin() OR admin email`) |
| `contact_events` | `010` | `Anyone can log contact events` (INSERT, `auth.role() IN ('anon','authenticated')`); `Admins can read contact events` (SELECT). **No UPDATE or DELETE policy for anyone** — append-only, even for admins |
| `expiry_notifications` | `012` | `Admins can manage expiry notifications` (ALL, admin); `Service role can insert expiry notifications` (INSERT, `auth.role() = 'service_role'`); `Admins can read expiry notifications` (SELECT, admin) |
| `suggestions` | `007` | `Anyone can view suggestions`; `Users can add suggestions` (INSERT, `user_id = auth.uid()`); `Owners can update own suggestions`; `Owners can delete own suggestions`; `Admins can delete any suggestion` |
| `suggestion_votes` | `007` | `Anyone can view votes`; `Users can vote on suggestions` (INSERT, `user_id = auth.uid()`); `Users can unvote` (DELETE, own) |
| `notifications` | `001` | `Anyone can read notifications` (SELECT, **`true`**) — see §15.5; `Admins can insert notifications` (INSERT, admin) |
| `notification_pool` | `004`, `005` | `Admins can manage notification pool`; `Anyone can read active pool`; `Auth users read pool`; `Auth users manage pool`; `Service role read pool` |
| `auto_push_log` | `004`, `005` | `Admins can read push logs`; `Auth users read logs`; `Service role insert logs` |
| `listings` | **dashboard** | Not reproducible. Only `Anyone can add listings` (INSERT, `TO authenticated`, `auth.role() = 'authenticated'`) lives in `008` — see §10.1, §20.1 |

The `auth.jwt() ->> 'is_admin' = 'true'` top-level-claim branch appears in the
pre-`030` policies of `listing_reviews`, `home_sections`, `banners`,
`notifications`, `suggestions`, `contact_events`, `expiry_notifications`,
`user_sessions` and `user_profiles`. It is **not forgeable** (a top-level claim
requires a service-role JWT to mint), so it is a defence-in-depth branch, not a
vulnerability.

#### Grocery

| Table | RLS | Policies |
| --- | --- | --- |
| `grocery_shops` | `013`, rewritten `014`/`019`/`023`/`027` | `Anyone can view grocery shops` (SELECT, `true`). `Admins can manage grocery shops` (**ALL**, `USING` and `WITH CHECK` both = admin claim OR admin email OR `auth.uid() = store_owner_id`) |
| `grocery_products` | `013`, `014` | `Anyone can view grocery products` (SELECT, `true`). `Admins can manage grocery products` (ALL, admin OR `auth.uid() IN (SELECT store_owner_id FROM grocery_shops WHERE id = shop_id)`) |
| `grocery_categories` | `014` | `Anyone can read categories` (SELECT, true). `Staff manage categories` (ALL, admin OR `auth.uid() IN (SELECT store_owner_id FROM grocery_shops WHERE id = store_id)`) |
| `grocery_subcategories` | `014` | `Anyone can read subcategories`; `Staff manage subcategories` (ALL, admin OR owner **of the parent category's store**, resolved through a subquery) |
| `grocery_orders` | `014` | `Customers read own orders` (SELECT, `auth.uid() = customer_id`); `Staff read store orders` (SELECT, admin OR owner of that order's store); `Admins can delete grocery orders` (DELETE, `018`, admin) |
| `grocery_order_items` | `014` | `Read order items via order` (SELECT, customer of the parent order OR admin OR the store's owner) |
| `grocery_order_status_history` | `014` | `Read status history via order` (SELECT, same predicate via the parent order) |
| `grocery_delivery_details` | `014` | `Read delivery details via order` (SELECT, same predicate) |
| `grocery_support_requests` | `014` | `Customers read own support`; `Staff read support`; `Staff update support` (admin OR owner of the order's store) |
| `grocery_config` | `014` | `Anyone reads grocery config` (SELECT, true); `Admins manage grocery config` (ALL, admin) |
| `grocery_catalog_items` | `020` | `Anyone can read grocery catalog` (SELECT, true) and **nothing else** — no INSERT/UPDATE/DELETE policy for any role. Immutable to every client |
| `grocery_list_requests` | `016`, `017` | `Customers read own list requests`; `Customers create list requests` (INSERT, `user_id = auth.uid()`); `Staff read store list requests`; `Staff update store list requests` (admin OR the store's owner); `Admin delete list requests` (`017`, DELETE, admin claim or email) |
| `grocery_push_log` | `023` | `Service role read push log` (SELECT, `auth.role() = 'service_role'`). **No INSERT policy** — writes happen inside `SECURITY DEFINER` call chains |
| `grocery_price_list` | seed | RLS enabled with **no policies at all**. Locked to every client role, including `service_role`-bypassed anon reads returning nothing |
| grocery item reviews | `021`+ | Written through the shared review path; admin-moderated by `ReviewsAdminScreen` |

**The `grocery_shops` shape is load-bearing, and slightly surprising:**

- `USING` and `WITH CHECK` are **identical** (`027`). A store owner can `UPDATE`
  their own store in place and `INSERT` a store owned by themselves.
- Because `WITH CHECK` is the same expression, and it reads
  `auth.uid() = store_owner_id` on the **new** row, an owner can re-point their
  store at any `store_owner_id` they choose — including `NULL`. The PRD's
  §6.9.6 claim that an owner "cannot hand it to someone else" holds; the claim
  that they cannot clear it is weaker than stated. See §20.10.
- There is **no DELETE policy at all** on `grocery_shops`. A store owner can
  never delete a store; only an admin can, via the `FOR ALL` policy's DELETE arm.
- `027` exists solely to fix `SQLSTATE 42P17` *infinite recursion detected in
  policy for relation grocery_shops*: the previous `WITH CHECK` subqueried
  `grocery_shops` from a policy on `grocery_shops`. **Requirement:** a policy on
  a table must never subquery that same table — break the cycle with a
  `SECURITY DEFINER` helper.

#### Events and ticketing

All event policies route admin checks through `public.event_is_admin()` — there
is no per-table `user_metadata` branch in this domain.

| Table | RLS | Policies |
| --- | --- | --- |
| `events` | `021` | `Guests view active events` (SELECT, `TO anon, authenticated`, `status = 'active'`); `Users view own booked events` (SELECT, `TO authenticated`, status in `active, completed, cancelled` AND an `EXISTS` on a booking of the caller); `Admins manage events` (ALL, `event_is_admin()`) |
| `event_ticket_types` | `021` | `View ticket types of visible events` (SELECT, visible event); `Admins manage ticket types` (ALL, `event_is_admin()`) |
| `bookings` | `021` | `Users read own bookings` (SELECT, `auth.uid() = user_id`); `Admins manage bookings` (ALL, `event_is_admin()`) |
| `booking_items` | `021` | `Users read own booking items` (SELECT, via the parent booking's `user_id`); `Admins manage booking items` (ALL) |
| `tickets` | `021` | `Users read own tickets` (SELECT, `auth.uid() = user_id`); `Admins manage tickets` (ALL) |
| `event_payment_settings` | `021` | `View payment settings of visible events` (SELECT, parent event `status = 'active'`); `Admins manage payment settings` (ALL) |
| `ticket_scan_logs` | `021` | `Admins read scan logs` (SELECT, `event_is_admin()`); `Admins insert scan logs` (INSERT, `event_is_admin()`) |

Note the two-tier event visibility: an anonymous visitor sees only `active`
events; a signed-in user who has booked also sees `completed` and `cancelled`
ones for that event. **No policy is scoped to a service role** — every event
table is reachable by `service_role` because RLS is bypassed there, not because
of a grant.

### 15.4 Column-level grants on `public.profiles`

Migration `030` replaced table-level `INSERT`/`UPDATE` with column grants. This
is the single most important privilege change in the repository.

```sql
REVOKE ALL ON public.profiles FROM anon;
REVOKE ALL ON public.profiles FROM authenticated;
GRANT SELECT                        ON public.profiles TO anon, authenticated;
GRANT INSERT (id, name, phone)      ON public.profiles TO authenticated;
GRANT UPDATE (name, phone, district) ON public.profiles TO authenticated;
```

| Column | anon | authenticated | service_role |
| --- | --- | --- | --- |
| `id`, `name`, `phone` | — | INSERT | all |
| `name`, `phone`, `district` | — | UPDATE | all |
| `role` | — | **none** | all |
| `email`, `created_at` | — | **none** | all |
| `SELECT` | granted, but RLS returns 0 rows (policies are `TO authenticated`) | own row per policy | all |

**Why `role` had to be closed.** Before `030`, `authenticated` held table-level
`UPDATE` on every column and the own-row policy let a user run

```
PATCH /rest/v1/profiles   { "role": "admin" }  ?id=eq.<own uid>
```

and grant themselves admin — which would have made every one of the
`is_admin()`-based policies forgeable. **A database-controlled role check is
only database-controlled if the role cannot be self-assigned.** Changing a role
now requires `service_role`.

`anon` keeps a table-level `SELECT` grant because `v_grocery_orders` is
`security_invoker` and joins `profiles`; RLS still resolves it to zero rows.

### 15.5 `notifications` is world-readable

`Anyone can read notifications` is `FOR SELECT USING (true)`. Every in-app
notification row — titles, bodies, `recipient_user_id`, `listing_id`, `order_id`
— is readable by an unauthenticated caller through PostgREST. See §20.11. This
is a real data-exposure issue, not a design choice, and it is the only place in
the schema where a permissive `USING (true)` exposes per-user rows.

### 15.6 `SECURITY DEFINER` discipline

Every function that writes rows the caller cannot write directly is
`SECURITY DEFINER` **with `SET search_path = ''` and a fully schema-qualified
body**. This is the house style, set by `030` and stated in
`supabase/README.md`:

```sql
CREATE OR REPLACE FUNCTION public.example()
RETURNS …
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''          -- REQUIRED: blocks search_path hijacking
AS $fn$
  SELECT … FROM public.table …
$fn$;
```

**`SECURITY DEFINER` is mandatory for the admin functions**, because the
`profiles` SELECT policies would otherwise hide the admin's own row from the
function's own `is_admin()` call. The same applies to
`admin_store_vendors()`, `admin_search_users()` and `admin_assign_store_owner()`
(`031`) and to `check_phone_exists()` (which must read `auth.users`, unreadable
by `anon`).

**The same discipline applies to the event RPCs.** All ~14 `event_*` functions
that gate on `event_is_admin()` are `SECURITY DEFINER`. They are trusted
arbitrarily, so `event_is_admin()`'s own correctness is the whole boundary.

`SECURITY INVOKER` is used for the six views, with `security_invoker = true` set
on all of them (§10.5). Before `030` they ran as their owner — a superuser that
bypasses RLS — and `v_grocery_orders` exposed every customer's name, phone and
delivery address to `anon`.

### 15.7 Function privilege model

Three grant tiers, `PUBLIC` always revoked first so an inherited default grant
can never widen access:

| Tier | Statement | Used by |
| --- | --- | --- |
| Client, signed-in | `REVOKE … FROM PUBLIC; GRANT EXECUTE … TO authenticated` | `grocery_place_order`, `grocery_advance_status*`, `event_*`, `renew_listing*`, `admin_bulk_renew`, `admin_set_expiry`, `admin_reset_password`, `delete_review` |
| Client, public | `… TO anon, authenticated` | `search_listings`, and the four pre-auth helpers below |
| Server only | the 4-line lock-down (§11.4) | `grocery_confirm_online_payment`, `event_gateway_register_order`, `event_gateway_confirm`, `check_expiry_reminders` |
| Pre-auth, deliberate | `… TO anon, authenticated, service_role` | `check_phone_exists` only — §6.1.2 |

`REVOKE EXECUTE … FROM service_role` appears in the lock-down block purely to
**clear any prior grant before re-granting**, so the block is idempotent.

**The four functions granted to `anon` must each justify it:**

| Function | Justification |
| --- | --- |
| `check_phone_exists(text)` | Runs before sign-in. Returns a boolean and nothing else — a narrow, deliberate enumeration oracle (§6.1.2, §31 SECTION 1) |
| `search_listings(text)` | Public search while signed out (AC-3.3) |
| `admin_store_vendors()` | `TO authenticated, service_role` — **not** anon; returns 0 rows for a non-admin instead of raising (§11.3) |
| `admin_search_users(text)` | same; `LIMIT 30`, no email match |

`031_missing_rpcs_setup.sql` ends with a `DO $assert$` block that fails the
migration if `anon` can reach any of the three admin functions, **or cannot**
reach `check_phone_exists`, if a parameter name changes, or if
`admin_store_vendors()` loses its `LEFT JOIN public.profiles`. This
post-condition style is the template for future migrations.

### 15.8 Storage

Three public buckets. RLS lives on `storage.objects`, and every policy is
bucket-scoped but **never path-scoped**.

| Bucket | Public | Contents | Policies on `storage.objects` |
| --- | --- | --- | --- |
| `listings` | yes | Listing photos; banners under `banners/` | `listings public read` (SELECT, no role restriction); `listings authenticated write` (INSERT, `TO authenticated`); `… update` (UPDATE); `… delete` (DELETE) |
| `grocery-lists` | yes | Customer shopping-list photos | `grocery-lists public read` / `… authenticated write` / `… update` / `… delete` |
| `grocery-products` | yes | Grocery product images (`015`) | `grocery-products public read` / `… auth write` / `… update` / `… delete` |

Plus `Public can list buckets` on `storage.buckets` (`SELECT USING (true)`).

**Consequences that a rebuild must decide on:**

- The `listings` read policy has **no `TO` clause**, so it is `PUBLIC` — which
  is redundant with `public = true` on the bucket but not harmful.
- The write/update/delete policies carry **no path prefix**. Any authenticated
  user can overwrite or delete **any** object in **any** of the three buckets,
  including another user's listing photos and a store owner's product images.
  See §20.4.
- Because objects are content-addressed (`{sha256}.jpg`), an overwrite is
  naturally a no-op for identical content — which is why this has never caused
  visible damage. It is still an authorisation gap.
- Buckets are created idempotently by `008` / `015` with
  `ON CONFLICT (id) DO UPDATE SET public = EXCLUDED.public`, so a re-run cannot
  accidentally privatise them.

### 15.9 Realtime

`notifications` and `grocery_orders` are in the `supabase_realtime` publication
with `REPLICA IDENTITY FULL`, so UPDATE payloads carry the columns the client
filters on. **Realtime honours RLS** (`supabase_realtime.messages` +
`postgres_changes` with RLS enabled), which is what stops customer A from
subscribing to customer B's order stream.

The grocery channel name embeds the user id and a timestamp —
`grocery-orders-${userId.hashCode}-${…}` — so it is unique per session and
avoids channel-name collisions between two signed-in users on one device.

### 15.10 What a client can never do

| Attempt | Result |
| --- | --- |
| Grant itself `role = 'admin'` | No column grant (§15.4) |
| Forge admin via `user_metadata` | `030` removed the branch from all SQL |
| Choose the price of a grocery line | `grocery_place_order` reads `grocery_products.price` |
| Choose the amount charged | Every function computes `round(row.total * 100)` |
| Oversell a ticket tier | `SELECT … FOR UPDATE` + re-count inside `event_create_booking` |
| Double-redeem a ticket | Conditional `UPDATE … WHERE ticket_status = 'active' RETURNING id` |
| Read another customer's order | `grocery_orders` SELECT policies + `userClient` reads |
| Read any customer's data via a view | `security_invoker = true` on all six views |
| Moderate a listing without being admin | Every moderation write is admin-gated by RLS |
| Delete a shopping list | `017` grants DELETE to admins only — store owners get 403 even from a crafted client |
| Read `auth.users` | Views no longer join it; `admin_search_users` is admin-gated and returns only 4 columns |
| Read `grocery_price_list` | RLS on, zero policies |

### 15.11 Preconditions and known exposure

- **`.env` was committed as `assets/.env` and has been removed from git and disk.**
  The `CHANGELOG.md` `[Unreleased] → Security` block records that the Supabase
  and Razorpay values in it **must be treated as exposed and rotated**. Rotation
  is an operator action; the repository only removed the file. See §20.12.
- `SUPABASE_ANON_KEY` and `RAZORPAY_KEY_ID` are publishable by design (P5) and
  being readable in the bundle is expected. Rotation of the **anon** key is a
  Supabase project setting; the service-role key and the Razorpay key secret are
  Edge Function secrets and were never in git.
- `.gitignore` covers `.env.*`, `**/service-role*.json`, `*.pem` and
  `android/key.properties`, `android/app/google-services.json`,
  `android/app/upload-keystore.jks`, `ios/Runner/GoogleService-Info.plist`.

---

## 16. Notifications

### 16.1 One pipeline, three channels, one `notifications` table

```
                    ┌──────────────────────────────────────────┐
  SQL (grocery_*,   │  INSERT INTO public.notifications …      │──▶ Realtime
  event_*, triggers)│  title, body, notification_type,         │    (in-app
                    │  recipient_user_id, listing_id, order_id │     snackbar)
                    └───────────────┬──────────────────────────┘
                                    │ grocery_notify() also calls
                                    ▼
                    ┌──────────────────────────────────────────┐
                    │  grocery_push() → net.http_post          │──▶ FCM v1
                    │  → order-push-notify                     │    (push)
                    │  → auto_push_log (audit)                 │
                    └──────────────────────────────────────────┘

  pg_cron (8×/day) ─▶ auto-push-notifications ─▶ FCM v1 broadcast + auto_push_log

  device clock     ─▶ AutoNotificationService ─▶ flutter_local_notifications
                                                    (scheduled local, offline)
```

**The `notifications` table is the single source of truth for in-app delivery.**
Push is a best-effort mirror of it, and scheduled local notifications bypass it
entirely because they are generated on the device.

### 16.2 `notifications` row shape

| Column | Purpose |
| --- | --- |
| `title`, `body` | Copy. **Server-generated and English-only** (§16.6) |
| `image_url` | Optional image, `listings` bucket |
| `sent_by` | FK. For grocery, **the owner's own uid** — not the actor — so the row is visible to the recipient |
| `notification_type` | Routing key. The client switches on it to choose the tap-through target |
| `recipient_user_id` | Targeted recipient; `null` for a broadcast |
| `listing_id`, `order_id` | Deep-link targets. `listing_id` has **no FK**, so a notification outlives a deleted listing |
| `created_at` | Ordering |

Indexes: `recipient_user_id`, `order_id`, `notification_type`.
`REPLICA IDENTITY FULL`, and the table is in `supabase_realtime`.

### 16.3 Channel 1 — in-app realtime

`NotificationService` (`lib/core/services/notification_service.dart`).

| Concern | Implementation |
| --- | --- |
| Notification channel | `.channel('notifications-channel')`, `.on('postgres_changes')` |
| Grocery channel | `.channel('grocery-orders-${userId.hashCode}-${microsecondsSinceEpoch}')` on `grocery_orders` |
| Start | `NotificationService.startListening(context)` / `startGroceryListening(...)`, driven by `NotificationListenerWrapper` |
| Auth bridge | `NotificationListenerWrapper` subscribes to `onAuthStateChange` and (re)starts the subscriptions per session, disposing them in `dispose()` |
| Stop | `stopListening()` / `stopGroceryListening()` — both `unsubscribe()` the channel |
| Surface | Floating snackbar via one `_snack(...)` helper |

**Tap-through**

| Payload | Destination |
| --- | --- |
| `listing_id` present | `ListingDetailsScreen(listingId)` |
| `order_id` present | `OrderTrackingScreen(orderId)` — context-free, uses `appNavigatorKey` |
| grocery INSERT on `grocery_orders` | `_groceryNewOrderSnack` — a store owner sees "new order" |
| grocery UPDATE on `grocery_orders` | `_groceryStatusSnack` — a customer sees the new status |

The grocery path deliberately does **not** use a `BuildContext`: it resolves the
navigator from `appNavigatorKey`, which is why that global key exists (§5.1).
This is what makes AC-14.1 work — a tap on a terminated app cold-starts through
`getInitialMessage`, rebuilds the navigator, and pushes the target.

### 16.4 Channel 2 — push (FCM)

`FCMService` (`lib/core/services/fcm_service.dart`).

| Step | Behaviour |
| --- | --- |
| Platform guard | `initialize()` returns early on web. **Web never attempts a push** (AC-14.3) |
| Init | `Firebase.initializeApp()` (Android options from `google-services.json`, iOS from `GoogleService-Info.plist`) |
| Permission | `requestPermission()`; Android 13+ `POST_NOTIFICATIONS` |
| Token | `getToken()` → `storeToken(token)` |
| Upsert | `device_tokens` with `ON CONFLICT` on the unique `token`. One row per device; re-login rotates the owner |
| Background handler | `@pragma('vm:entry-point') _firebaseMessagingBackgroundHandler` — required for messages while terminated |
| Foreground | `onMessage` → a local notification via `_showLocalNotification` |
| Cold start | `getInitialMessage()` → `_openFromPayload` |
| Tap | `onMessageOpenedApp` → `_openFromData` / `_openFromPayload` |
| Navigation | `FCMService.navigatorKey = appNavigatorKey`, set in `main.dart` before `runApp` |
| Routing | `data` map is all-`String`; `_openFromData` parses `order_id` / `listing_id` / `type`, then delegates |

**Send-side**, for completeness, is §14.8–§14.10: `send-notification`
(broadcast, admin only), `order-push-notify` (targeted, called from SQL),
`auto-push-notifications` (scheduled, called from `pg_cron`).

**Known weakness.** The stale-token problem is unhandled: an FCM 404/410 for an
unregistered token is recorded in `results` and discarded. `device_tokens` grows
forever and every dead token is re-attempted on every push. See §20.13.

### 16.5 Channel 3 — scheduled local notifications

`AutoNotificationService` (`lib/core/services/auto_notification_service.dart`).
Entirely device-side: no server, no network, works offline, and the copy follows
`LanguageProvider.lastLocaleCode`.

| Element | Value |
| --- | --- |
| Android channel | id `high_importance_channel`, name "High Importance Notifications" |
| Schedule window | `scheduleDaily({int dayCount = 4})` — 4 days ahead |
| Timezone | Resolved with the `timezone` package; the device's IANA zone is initialised at startup |
| Exact alarms | `_canScheduleExact()` probes the platform and degrades to inexact scheduling when `AndroidScheduleMode.exactAllowWhileIdle` is not permitted |
| `cancelAll()` | Full teardown, used when the user opts out |

**Template pools** — each `_AutoTemplate` carries an en/hi title+body pair and a
route:

| Pool | Size / shape |
| --- | --- |
| `_morningGreetings` | time-of-day |
| `_afternoonGreetings` | |
| `_eveningGreetings` | |
| `_nightGreetings` | |
| `_groceryAction` | re-engagement, tap route `grocery` |
| `_dandiyaAction` | festival/event, tap route `events` |
| `_occasionTemplates` | `Map<String, List<_AutoTemplate>>` keyed by occasion |
| `_extraInfo` | evergreen informational |

Greetings are **not** duplicated: `AutoNotificationService` reads the same
`FriendlyGreeting` that paints the dashboard header, so the notification and the
header can never disagree. Occasions covered: Navratri, Diwali, Holi, New Year,
Independence Day, Christmas.

`init()` also calls `_userFirstName()` and personalises the copy when a profile
name exists.

Tap handling: `_onNotificationResponse` → `_openRoute(payload)` → pushes
`GroceryHomeScreen` or `EventsBrowseScreen` through `appNavigatorKey`.

### 16.6 `notification_type` — the routing vocabulary

The client switches on this string, so it is a **contract**, not a label.

| `notification_type` | Recipient | Raised by |
| --- | --- | --- |
| `general` | all | Admin broadcast (`NotificationCenterScreen`), `sent_by = admin` |
| `NEW_LISTING` | admin | `fn_listing_notify` on transition into `approved` |
| `event_booking` | admin | `event_create_booking` |
| `NEW_LIST` | store owner + admin | `fn_list_request_notify` AFTER INSERT |
| `LIST_FEEDBACK` | customer | `fn_list_request_notify` AFTER UPDATE OF `status, feedback` |
| `ORDER_RECEIVED` | customer | `grocery_place_order` |
| `NEW_ORDER` | store owner + admin | COD order placed, **or** online payment confirmed |
| `ORDER_UPDATED` | customer | Customer edited an order; or all items confirmed available |
| `ORDER_CANCELLED` | store owner + admin | Any cancellation path |
| `ORDER_ACCEPTED` / `ORDER_REJECTED` | customer | `accept` / `reject` |
| `ORDER_PREPARING` / `ORDER_PACKED` / `ORDER_OUT_FOR_DELIVERY` / `ORDER_DELIVERED` | customer | the matching `p_action` |
| `DELIVERY_FAILED` | customer | `delivery_failed` |
| `ORDER_DELAYED` | customer + admin | `add_delay` |
| `ITEM_UNAVAILABLE` | customer | `grocery_review_items` found an unavailable line |
| `CUSTOMER_CONFIRMATION_REQUIRED` | store owner | same |
| `SUPPORT_REQUESTED` | store owner + admin | `grocery_support_request` |

Plus a **neutral status mirror** on every one of the 7 status-changing staff
actions: title `'Order ' || replace(to,'_',' ')`, body `'Order is now … .'`,
sent to the store owner and admin so their own list stays in sync.

`grocery_push_log` and `auto_push_log` are the delivery audit trails (§16.7).

### 16.7 Failure handling

> **P4 applied to notifications.** A notification failure must never fail a
> business operation. `grocery_notify()` wraps both the `notifications` insert
> and the `grocery_push()` call in `EXCEPTION WHEN OTHERS` and swallows the
> error. An order that transitions correctly with a dead push endpoint is the
> expected failure mode, not a bug.

| Failure | Behaviour |
| --- | --- |
| `grocery_push` HTTP error | Never raises; logs to `grocery_push_log` (`result`, `error`) |
| `notifications` insert error | Swallowed by `grocery_notify` |
| FCM per-token error | Counted in `failed`; other tokens still get the message |
| `FCM_SERVICE_ACCOUNT` missing | 500, logged; in-app delivery is unaffected |
| `pg_net` unavailable (free tier) | In-app realtime still works; only push is skipped |
| Realtime disconnect | Client resubscribes on the next auth-state change; no queue |
| Local scheduling denied | Degrades to inexact via `_canScheduleExact()` |

### 16.8 Bilingual coverage — incomplete by design

| Content | en | hi |
| --- | --- | --- |
| `lib/l10n/translations.dart` keys | yes | yes |
| `FriendlyGreeting` greetings and wishes | yes | yes |
| `AutoNotificationService` templates | yes | yes |
| `legal_documents.dart` (privacy, terms) | yes | yes |
| `app_updates.title_en/hi`, `message_en/hi` | yes | yes |
| **Server-generated notification copy** | yes | **no** — SQL string literals are English only (§20.7) |

A Hindi-locale user therefore sees bilingual greetings and local notifications
but **English** for every grocery and event notification. Fixing this requires
a locale on the notification row and translated copy in the SQL bodies, or
sending a `locale` to the send endpoint.

### 16.9 Force update — a fourth, non-notification channel

`UpdateService.checkForUpdate()` reads the single active `app_updates` row and
compares it against `package_info_plus`'s installed version.

| Comparison | `UpdateStatus` | Effect |
| --- | --- | --- |
| `installed < min_version` | `forced` | `ForceUpdateGate` overlays `ForceUpdateScreen` on the whole app |
| `installed < latest_version` **and** `force_update` | `forced` | same |
| `installed < latest_version` | `optional` | A dismissable prompt |
| otherwise | `none` | nothing |

`ForceUpdateGate` is installed in `MaterialApp.builder`, **outside** the
navigator, so navigation cannot escape it. `ForceUpdateScreen` has exactly one
action — **Update Now** → the Play Store via `url_launcher` — a bilingual title
and message, and no dismiss affordance (AC-14.4).

**Web is exempt.** The web build updates through the Flutter service worker and
`version.json` (§18.4), not through the gate.

---

## 17. Seed data

```
supabase/seeds/
├── 001_grocery_category_seed.sql                  1.5 KB   37 lines
├── 002_event_ar_dandiya_night_seed.sql            3.5 KB   85 lines
└── chandan_price_list/
    ├── 000_grocery_chandan_price_list_seed.sql   16.0 KB  333 lines  ← apply
    ├── 001_grocery_chandan_price_list_part1.sql  19.8 KB  342 lines  ← data
    ├── 002_grocery_chandan_price_list_part2.sql  20.5 KB  342 lines
    ├── 003_grocery_chandan_price_list_part3.sql  20.3 KB  342 lines
    ├── 004_grocery_chandan_price_list_part4.sql  20.2 KB  342 lines
    ├── 005_grocery_chandan_price_list_part5.sql  20.8 KB  342 lines
    └── 006_grocery_chandan_price_list_part6.sql  20.4 KB  342 lines
```

**Seeds are idempotent by design and safe to re-run.** They are the *only* files
in `supabase/` where that is true of the whole file, not just the statements.
`diagnostics/` is also re-runnable but only because it never mutates.
`migrations/` is re-runnable statement by statement; `rollback/` and
`superseded/` are not safe to run at all.

### 17.1 `001_grocery_category_seed.sql` — the standard category set

A single `DO $$` block that walks `grocery_shops` in `id` order and, **for each
store that currently has zero categories**, inserts the 12-row default set:

| `sort_order` | `name` |
| --- | --- |
| 5 | Essentials |
| 10 | Dairy Products & Eggs |
| 20 | Fresh Fruits & Vegetables |
| 30 | Masala & Spices |
| 40 | Oil & Ghee |
| 50 | Grains, Rice & Dal |
| 60 | Sugar, Salt & Staples |
| 70 | Beverages & Drinks |
| 80 | Snacks & Biscuits |
| 90 | Bakery & Breakfast |
| 100 | Personal Care |
| 110 | Household & Cleaning |

**Guard: `IF v_count = 0`.** A store that has already customised its categories
is left completely untouched, so re-running never resets an owner's work.

The same 12 names are available in-app from the store owner's Categories screen
via the wand button, so a new store is not dependent on this seed. There is no
subcategory seeding here.

### 17.2 `002_event_ar_dandiya_night_seed.sql` — the reference event

A worked example of the whole ticketing domain, written to be re-runnable and
non-destructive.

| Field | Value |
| --- | --- |
| `event_code` | `AR` (goes into every ticket number: `OD-AR-XXXXXX`) |
| `event_name` | AR presents Dandiya Night |
| `event_type` | `dandiya` |
| `event_date` | `2026-10-14`, `19:00`, no end time |
| `venue_name` | Ashok's Stay & Banquet |
| `venue_address` | Ashok Singh Kothi, Opposite Titu Cinema, Civil Lines, Balrampur 271201 |
| `location` | Civil Lines, Balrampur |
| `organizer_name` | Anshu & Reshma |
| `organizer_contact` | Anshu: 9161873793, Reshma: 9834934173 |
| `status` | `draft` — deliberately unpublished, so publishing is a human decision |
| `featured_on_home` | `false` |
| `max_tickets_per_order` | `10` |
| `banner_image` | `''` — a designed fallback renders instead |

Ticket tiers, upserted on the `UNIQUE (event_id, name)` conflict target:

| `name` | `age_rule` | `total_quantity` |
| --- | --- | --- |
| Ladies | — | 100 |
| Kids (6-11 years) | 6–11 years | 100 |

**Idempotency and safety properties**

- `INSERT … ON CONFLICT (event_code) DO NOTHING` — the event row is never
  overwritten, so **admin edits survive a re-run**. The file then re-reads the
  id by `event_code` and raises if it is somehow absent.
- Ticket types are upserted by `(event_id, name)`. `active` and quantity admin
  edits are re-applied; **`sold_quantity` is never reset or written** — the seed
  does not have that column in its insert list at all.
- The description carries the free-per-child rule
  (`Children below 5 years enter free`) and the included-items note, because
  there is no per-child free-ticket mechanic.

The file's closing note is the intended workflow: *after running once, edit
everything from the admin panel — ticket types, prices, age rules and stock all
live there.*

### 17.3 The Chandan price list — a bulk price import as an engineering case study

The most substantial seed in the repository, and a worked example of how to load
a real shop's price sheet without corrupting a live catalogue.

**Source**

| | |
| --- | --- |
| Sheets | `CHANDAN FDX JPS 25.xlsx` (Sheet1) + `Copy of CHANDAN FDX JPS 58.xlsx` (Sheet1 + Sheet2) |
| Columns | `S.N \| ITAM NAME \| MRP \| RATE` |
| Rows | 1637 priced lines → **1620 after de-duplication** |
| Target store | `grocery_shops.id = 1`, Jaidev Prasad Sindhi |
| Column mapping | `price` ← **RATE** (the large number, what the customer pays); `mrp` ← **MRP** (drawn struck through) |
| Prerequisite | `029_grocery_mrp_setup.sql` must be applied first — it adds `grocery_products.mrp` |

**Why it is split into 7 files.** Carried inline, the whole list was a single
~111 KB statement. The Supabase SQL editor and MCP tooling POST to
`api.supabase.com` and the request failed with a bare `Failed to fetch`. Six
~20 KB parts get through; one 111 KB statement does not.

**Run order — load the parts first, apply last**

```
001 … 006   park the rows in grocery_price_list (ON CONFLICT (shop_id, seq) DO UPDATE)
000         read them back and price the catalogue
```

The parts are pure data. All logic lives in `000`.

**The staging table** `grocery_price_list` (§10.3) exists only for this
transfer: `shop_id`, `seq`, `name`, `price`, `mrp`, `unit`, PK `(shop_id, seq)`,
RLS on with **no policies**. The app never reads it.

**The matching problem.** The live catalogue was imported from the same sheets,
but with the pack size split into `unit` and the name in title case — so the
sheet name never equals the product name:

```
sheet    AASHIRVAAD SALT 1KG
product  Aashirvaad Salt   /  unit = 1 kg
```

A plain name compare would have inserted **1620 duplicate products** next to the
existing ones. Four `IMMUTABLE` helper functions are created for the comparison:

| Function | Does |
| --- | --- |
| `fn_grocery_norm_name(text)` | `upper` + `btrim`, strip `B1G1`, normalise `&` spacing, strip a trailing pack token, drop a trailing `+`, squeeze spaces |
| `fn_grocery_norm_pack(text)` | `GMS/G → G`, `KGS/KG → KG`, `N(PADS|PKTS) → N PC`, `PCS → PC` |
| `fn_grocery_core_pack(text)` | `fn_grocery_norm_pack` after removing `B1G1`, an `N+M ` wrapper, and a **doubled** quantity — `"300+300GM"` is one pack offered twice, so it collapses to a single pack; `"100+50ML"` is a genuine two-pack combo and is left alone |
| `fn_grocery_match_name(text)` | `fn_grocery_norm_name` with `POW`/`PWD` → `POWDER` |

They are functions, not inline expressions, so the normalisation can be
inspected later with `SELECT fn_grocery_norm_name('AASHIRVAAD SALT 1KG'),
fn_grocery_core_pack('375GM');`.

**Three escalation stages, in order**

| Stage | Match | Example it exists for |
| --- | --- | --- |
| **A** | normalised name **+** normalised pack | the exact hit |
| **C** | `POW`→`POWDER` name **+** same pack | the Excel abbreviates |
| **D** | same name **+** pack equal after the buy-one-get-one wrappers, **or** no pack on file | `1+1` / `B1G1` offer rows, or a product with no pack recorded |

Each stage requires **`count(*) = 1`** on a pre-normalised temp table
(`x_prod`, built with a `taken` flag). This guarantees two properties that
matter more than coverage: **a product is never handed to two sheet rows**, and
an ambiguous match is skipped rather than guessed.

**Two deliberate non-actions.** A matched row with `r.price > ` the live price
is **skipped and reported**, never applied — the seed will not raise a
customer's price, and three such rows also listed an MRP *below* the RATE, i.e.
sheet typos. Rows the sheet does not list keep their price and get no MRP, so
the app shows one number rather than a misleading strike.

**Output.** `RAISE NOTICE` reports, in order: store, matched exact, matched
synonym, matched loose, **total repriced**, skipped-unmatched,
skipped-price-rise, products in store, and how many now render a struck MRP.
Unmatched and price-rise rows are spelled out individually up to **40** entries,
with an explicit count of the remainder — dumping all of them would be tens of
KB of NOTICE travelling back through a dashboard, which is its own failure mode.

**Re-run behaviour.** Every stage is 1:1 and an already-applied row re-matches
to itself, so a second run is a no-op. Nothing is inserted, deleted, hidden or
re-categorised, and no shop, stock, image, sort-order or visibility value is
touched. `grocery_catalog_items.suggested_price` / `suggested_mrp` follow along
automatically via the existing `grocery_products → grocery_catalog_items` sync
trigger.

**Hard pre-conditions** — the file refuses to do anything partial:

- the store resolves (`id = 1`, else any store named `Sindhi`), else `RAISE`;
- `grocery_price_list` has rows for that shop, else `RAISE`;
- `grocery_price_list` has **at least 1620** rows, else `RAISE` — this is what
  catches a part file that failed to load.

### 17.4 Seed inventory summary

| Seed | Target | Rows | Idempotent because |
| --- | --- | --- | --- |
| `001_grocery_category_seed.sql` | `grocery_categories` | 12 per empty store | guarded by `IF v_count = 0` |
| `002_event_ar_dandiya_night_seed.sql` | `events`, `event_ticket_types` | 1 + 2 | `ON CONFLICT (event_code) DO NOTHING`; tiers on `UNIQUE (event_id, name)`; never writes `sold_quantity` |
| `chandan_price_list/001…006` | `grocery_price_list` | 1620 | `ON CONFLICT (shop_id, seq) DO UPDATE` |
| `chandan_price_list/000` | `grocery_products` | ~1600 repriced | 1:1 matching; already-applied rows re-match to themselves |

> **Not seeded.** `banners`, `home_sections`, `notification_pool`,
> `app_updates`, `grocery_shops` and `profiles` have no seed file — they are
> operator-entered in production. The `home_sections` shape the dashboard expects
> is documented in §6.2, and `profiles` must be created by signup. A rebuild must
> insert at least one `app_updates` row and one `banners` row by hand or the
> dashboard and the update check both look broken.

---

## 18. Build, deploy and operations runbook

### 18.1 The one thing to understand first

> **The repository root is the web document root.**

Hostinger serves this repository's root directory directly as the website. The
Flutter web build output is **committed at the root**, not in `build/`, and
`.gitignore` deliberately does not ignore it. `build/web/` is *not* the deployed
copy — the root is. Skipping the copy step is the most common reason a
"successful" build does not change the live site.

### 18.2 Prerequisites

| Tool | Version | Needed for |
| --- | --- | --- |
| Flutter | 3.44.x / Dart `^3.12.0` | everything |
| PowerShell 7 (`pwsh`) | any | `tool/build_web.ps1` |
| Supabase CLI | any | migrations, secrets, functions |
| Node.js | 18+ | `node server.js` local preview only |
| Xcode + signing | — | iOS, from macOS only |

`.env` at the repository root, from `.env.example`:

```
SUPABASE_URL=
SUPABASE_ANON_KEY=
RAZORPAY_KEY_ID=
```

The script **refuses to build** if any is missing or blank.

### 18.3 First run, in order

```bash
# 1. Client config
cp .env.example .env           # PowerShell: Copy-Item .env.example .env

# 2. Schema.  profiles and listings are NOT in migrations - create them first.
#    See 10.1 and 20.1.
supabase login
supabase link --project-ref <ref>
for f in supabase/migrations/[0-9]*.sql; do
  supabase db query --linked -f "$f"      # numeric order is load-bearing
done

# 3. Storage buckets + policies
supabase db query --linked -f supabase/migrations/008_storage_buckets_setup.sql
supabase db query --linked -f supabase/migrations/015_grocery_products_bucket.sql

# 4. Seed data
supabase db query --linked -f supabase/seeds/001_grocery_category_seed.sql
supabase db query --linked -f supabase/seeds/002_event_ar_dandiya_night_seed.sql
# price list: 001..006 first, then 000
for p in supabase/seeds/chandan_price_list/00[1-6]*.sql; do
  supabase db query --linked -f "$p"
done
supabase db query --linked -f supabase/seeds/chandan_price_list/000_*.sql

# 5. Edge Function secrets + deploy
supabase secrets set \
  RAZORPAY_KEY_SECRET=… \
  FCM_SERVICE_ACCOUNT="$(cat fcm.json)"
for fn in razorpay-create-order razorpay-verify \
          grocery-create-order grocery-verify \
          send-notification order-push-notify auto-push-notifications; do
  supabase functions deploy "$fn" --no-verify-jwt
done

# 6. Client
flutter pub get
flutter analyze          # must be clean
flutter test
```

Then verify: §18.7.

### 18.4 Web release (Hostinger)

```powershell
pwsh tool/build_web.ps1
Copy-Item -Path build\web\* -Destination . -Recurse -Force -Exclude .last_build_id
git add -A && git commit -m "..."      # the root files ARE the deployed site
```

The script:

1. reads `.env` from the repository root,
2. verifies `SUPABASE_URL`, `SUPABASE_ANON_KEY`, `RAZORPAY_KEY_ID` are present
   and non-empty and **exits non-zero** if not,
3. runs `flutter build web --release` with those three as `--dart-define`,
4. prints a sanity check confirming the values appear in `main.dart.js`.

**Why plain `flutter build web` breaks the site.** `pubspec.yaml` declares `.env`
as a bundled asset, and Hostinger serves that asset with **HTTP 403**. The
client resolves an empty Supabase URL, throws during start-up, and the visitor
gets a **blank white screen**. `lib/config/supabase_config.dart` therefore
resolves in the order `--dart-define → .env asset → empty string`, and
`lib/main.dart` skips `dotenv.load()` entirely when `kIsWeb`. If the live site
starts showing a white screen, the build was made without
`tool/build_web.ps1`.

**Root files that must stay tracked:** `index.html`, `main.dart.js`,
`flutter.js`, `flutter_bootstrap.js`, `flutter_service_worker.js`, `canvaskit/`,
`manifest.json`, `favicon.png`, `icons/`, `version.json`, `robots.txt`,
`sitemap.xml`, `.htaccess`, `privacy-policy/`, `delete-account/`, `logo.png`.
Generated `assets/` subfolders (`AssetManifest.bin`, `packages/`, `shaders/`,
`fonts/`) **are** ignored.

> `web/` holds the **source** of `index.html`, `manifest.json`, `robots.txt`,
> `sitemap.xml`, `icons/` and `favicon.png`; the root holds the deployed copies.
> Edit a shell file in `web/` **and** re-copy it, or the next build silently
> reverts the change.

**Caching split** (`.htaccess`): `index.html`, `flutter_bootstrap.js`,
`flutter_service_worker.js`, `version.json`, `main.dart.js` get
`no-cache, no-store, must-revalidate`; images and `wasm` get a one-year expiry.
Never put a long-lived cache header on the app shell.

**The `privacy-policy-2` redirect.** The folder shipped with a leftover `-2`
suffix from a duplicate upload. It is now `privacy-policy/`, and the old path is
preserved with a **301** in **both** `.htaccess` (`RedirectMatch 301`) and
`server.js` (`res.writeHead(301)`), both handling the trailing-slash variant. If
you reintroduce a rename here, add the redirect in both files.

### 18.5 Android and iOS

```bash
flutter build appbundle --release     # Play Store
flutter build apk --release           # sideload / QA
flutter build ipa --release           # iOS, from macOS
```

Signing reads `android/key.properties` (git-ignored) with `storeFile`,
`storePassword`, `keyAlias`, `keyPassword`. `android/app/google-services.json`,
`android/app/upload-keystore.jks` and `ios/Runner/GoogleService-Info.plist` are
git-ignored. iOS push needs an APNs key uploaded to the Firebase project, and
`LSApplicationQueriesSchemes` for `razorpay_flutter`.

### 18.6 Database and function changes

```bash
# new migration: 032_*.sql, never edit an applied one
supabase db query --linked -f supabase/migrations/032_grocery_x_setup.sql

# re-apply a policy-heavy migration is safe (DROP POLICY IF EXISTS first)
supabase db query --linked -f supabase/migrations/030_security_advisor_fix.sql

# a redeploy is the whole change
supabase functions deploy <name> --no-verify-jwt
```

Migrations must be independently re-runnable (`IF NOT EXISTS`,
`DROP POLICY IF EXISTS` first, `CREATE OR REPLACE FUNCTION`) so a partial failure
is retried rather than debugged. Use `numeric` for money, `timestamptz` for
timestamps, and a `CHECK` constraint rather than a Postgres `ENUM` (an
`ALTER TYPE … ADD VALUE` cannot run inside a transaction). **Schema changes ship
in the same PR as the code that needs them.**

### 18.7 Post-deploy checklist

```bash
flutter analyze        # no new issues
flutter test
pwsh tool/build_web.ps1
Copy-Item build\web\* . -Recurse -Force -Exclude .last_build_id
```

On the live site:

- [ ] The app boots — **not** a white screen.
- [ ] A category browse loads listings (proves the Supabase config resolved).
- [ ] A grocery checkout reaches the Razorpay screen (proves the key id baked).
- [ ] `https://onedistrict.in/privacy-policy/` loads and
      `…/privacy-policy-2/` **301s** to it.
- [ ] `https://onedistrict.in/delete-account/` loads.
- [ ] `robots.txt` and `sitemap.xml` are served as text, not downloaded.
- [ ] Hard-refresh: the service worker picks up the new `version.json`.

### 18.8 Operational diagnostics

There is no observability stack. Diagnosis is a set of SQL tables and four
read-only probes.

| Symptom | Query |
| --- | --- |
| "The store button does nothing" | `SELECT * FROM grocery_push_log WHERE action LIKE 'advance:%' ORDER BY id DESC` — the wrapper logs uid, email, is_admin and the order status per call (§12.5) |
| "Did the push go out?" | `SELECT * FROM auto_push_log ORDER BY sent_at DESC` |
| "Is the store even receiving pushes?" | `SELECT user_id, platform, created_at FROM device_tokens ORDER BY created_at DESC` |
| "Why can't this store accept orders?" | `supabase/diagnostics/grocery_accept_probe.sql` |
| "What is the order state machine doing?" | `supabase/diagnostics/grocery_advance_diag.sql` |
| "Is it the app or this store's data?" | `supabase/diagnostics/grocery_diag.sql` |
| "Do the RPCs still round-trip?" | `supabase/diagnostics/grocery_rpc_test.sql` |
| "What does the DB actually have?" | `SELECT p.proname FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace WHERE n.nspname = 'public' ORDER BY 1;` |
| "Is it the gateway or us?" | Razorpay dashboard; `gateway_order_id` / `payment_ref` on the row |

`diagnostics/` never mutates data and is never part of a deploy.
`ticket_scan_logs` records **every** gate scan including misses, and
`grocery_order_status_history` is an append-only audit trail with
`from_status` nullable, so the first row of an order reads `NULL → <initial>`.

### 18.9 Operator runbooks

**Force an update.** Insert or update the single `active` row in `app_updates`:

| Field | Effect |
| --- | --- |
| `min_version` | Everyone below this is blocked |
| `latest_version` | The "an update exists" threshold |
| `force_update` | Makes the update non-dismissable |
| `update_url` | Where **Update Now** goes (Play Store) |
| `title_en/hi`, `message_en/hi` | Bilingual blocker copy |
| `active` | Set `false` to disable the check entirely |

**Publish a banner.** `image_url` (in the `listings` bucket, ideally under
`banners/`), `link_type` = `url` \| `event`, `event_id` when `event`, `active`,
`sort_order`. Max 20 (`BannerService.maxBanners`); the admin UI refuses the 21st.

**Open a store.** `admin_create_store(...)`, then
`admin_search_users('98…')` → `admin_assign_store_owner(store_id, owner_id)`.
`owner_id = NULL` removes the vendor. Use `StoreVendorsAdminScreen` instead — it
wraps all three.

**Reset a customer's password.** `admin_reset_password(phone, newPassword)` via
`ResetPasswordAdminScreen`. The customer cannot do this themselves: the email is
synthetic and the reset mail is not deliverable (§6.1.4).

**Send a broadcast.** `NotificationCenterScreen` → inserts a `notifications` row
(`sent_by = admin`, `recipient_user_id = null`) and then calls
`send-notification`. Not transactional — a failed push can leave an in-app-only
notification.

**Redact or remove personal data.** Delete the `notifications` row, then the
`contact_events` rows, then the `profile`, then the `auth.users` row. There is no
self-serve account deletion in-app; `/delete-account/` documents the manual
process.

**Roll back a bad migration.** `supabase/rollback/security_advisor_rollback.sql`
reverses `030`. **Read the whole script first** — it re-opens the
privilege-escalation holes `030` closed, in particular making
`public.profiles.role` client-writable again. Only to recover from a migration
that broke something, and re-apply `030` immediately afterwards.

### 18.10 Local preview

```bash
node server.js          # :8080, convenience only — not production
```

Serves the repository root (so the committed build is previewed as-is) and
mirrors the `.htaccess` 301 for `privacy-policy-2`.

---

## 19. Definition of done / acceptance criteria

A change is done when **all** of the following hold. These are process rules, in
addition to the per-feature ACs in §6.

### 19.1 For a code change

| # | Gate |
| --- | --- |
| D1 | `flutter analyze` is clean. `flutter_lints ^6.0.0` — no `ignore:` added to silence a finding |
| D2 | `flutter test` passes. The suite is currently **one** `test/widget_test.dart`; a change to a covered path adds a test |
| D3 | Every new user-facing string exists in **both** `en` and `hi` in `translations.dart` (P7) |
| D4 | No screen displays a raw Postgres error, raw Auth error or stack trace — all failures go through `userErrorMessage` (P4) |
| D5 | No secret added to the client. Only `SUPABASE_ANON_KEY` and `RAZORPAY_KEY_ID` are publishable (P5) |
| D6 | No new table/column/RPC/grant without a numbered migration in the **same** change |
| D7 | Every admin write path calls `CacheService.invalidateAll()` (§7.4) |
| D8 | Every gated action calls `requireLogin(context)` first and returns early on `false` (§7.1) |
| D9 | `CHANGELOG.md` updated under `[Unreleased]`, Keep-a-Changelog format |
| D10 | If a screen or RPC is added, §5.4 / §11 in this document is updated in the same change |

### 19.2 For a schema change

| # | Gate |
| --- | --- |
| S1 | A **new** numbered file `032_*.sql`. Never edit an applied migration |
| S2 | Idempotent: `CREATE TABLE IF NOT EXISTS`, `DROP POLICY IF EXISTS` before `CREATE POLICY`, `CREATE OR REPLACE FUNCTION`, `ON CONFLICT` on every insert that can repeat |
| S3 | RLS enabled, and a policy exists for **every** operation the app performs. A table with RLS and no policy is unreachable — say so in a comment if intended |
| S4 | Any `SECURITY DEFINER` function sets `search_path = ''` and fully qualifies every object |
| S5 | `REVOKE … FROM PUBLIC` first, then `GRANT EXECUTE` to named roles only. Use the 4-line lock-down for service-role-only functions |
| S6 | Admin checks use `public.is_admin()` or `public.event_is_admin()`. **`user_metadata` and `raw_user_meta_data` are forbidden** — both are user-writable |
| S7 | Column-level grants for any table where a client writes a subset of columns (the `profiles` pattern) |
| S8 | No policy subqueries its own table. Break the cycle with a `SECURITY DEFINER` helper |
| S9 | Any new view is created `WITH (security_invoker = true)` and granted `SELECT` only, never `ALL` |
| S10 | Money is `numeric`; timestamps are `timestamptz`; prefer `CHECK` over `ENUM` |
| S11 | Post-conditions asserted in a `DO $assert$` block where the grant or signature is load-bearing (the `031` template) |
| S12 | A rollback path exists, or the change is documented as irreversible |

### 19.3 For a payment change

| # | Gate |
| --- | --- |
| P1 | The amount is read from the database row. **No amount, no total, no price ever comes from a request body** (P3) |
| P2 | The Razorpay signature is verified server-side with `HMAC-SHA256(order_id\|payment_id, RAZORPAY_KEY_SECRET)` and compared **constant-time** |
| P3 | The confirm RPC is `service_role`-only and one-shot (requires `payment_status = 'pending'`) |
| P4 | Replaying a verify request is safe and idempotent |
| P5 | A failed payment leaves the order in a state the customer can retry or cancel from, and never reaches the store |
| P6 | `RAZORPAY_KEY_SECRET` appears nowhere in the client, in `.env.example`, or in git |

### 19.4 For a state-machine change

| # | Gate |
| --- | --- |
| M1 | The transition table in §12 / §13 is updated in the same change |
| M2 | The `grocery_order_status_history` row is appended for every transition, with `changed_by_role` and a human `note` |
| M3 | Notifications fan out to **both** parties for a status change, and the fan-out table in §12.4 is updated |
| M4 | An illegal transition raises `INVALID_TRANSITION` and changes nothing |
| M5 | Any inventory decrement uses `GREATEST(n - c, 0)` and counts the correct row set so it cannot double-release |
| M6 | The gate classifier precedence in §6.11.3 is preserved: **booking status before ticket status** |

### 19.5 For a release

| # | Gate |
| --- | --- |
| R1 | `version:` bumped in `pubspec.yaml` **and** mirrored to `version.json` |
| R2 | An `app_updates` row written if a forced update is intended |
| R3 | `CHANGELOG.md` has a version section, not just `[Unreleased]` |
| R4 | Web built with `pwsh tool/build_web.ps1` and copied to the root; root files committed |
| R5 | `flutter analyze` clean, `flutter test` passing |
| R6 | §18.7 checklist executed against the live site |
| R7 | `privacy-policy` and `delete-account` still load — store-review requirement |
| R8 | Hard-refresh confirms the service worker picked up the new `version.json` |

### 19.6 Definition of "known issue"

An entry in §20 must state the **behaviour**, the **consequence**, and the
**recommended fix**. A defect with no recorded fix is a decision, and needs one
before it ships.

---
