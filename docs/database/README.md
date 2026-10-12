# Database

Schema, relationships and the security model. This describes what exists today,
not an aspiration.

- [Where the schema lives](#where-the-schema-lives)
- [Table inventory](#table-inventory)
- [Row Level Security](#row-level-security)
- [Storage buckets](#storage-buckets)
- [RPCs](#rpcs)
- [Triggers](#triggers)
- [Conventions](#conventions)

---

## Where the schema lives

There is no ORM and no migration runner. The schema is the accumulated result of
the numbered files in `supabase/migrations/`, applied **in order**.

```
supabase/
├── migrations/     # numbered SQL, apply in order, never edit after applying
├── seeds/          # idempotent data loads, safe to re-run
├── diagnostics/    # read-only probes, never part of a deploy
├── rollback/       # emergency reversal scripts
└── superseded/     # historical, do NOT apply
```

Apply them from the Supabase SQL editor, or `supabase db push`. A fresh project
runs `001` through `029` in sequence.

---

## Table inventory

### Identity and platform

| Table | Purpose |
| --- | --- |
| `public.profiles` | User profile; `role` here drives admin privilege via `public.is_admin()` |
| `user_profiles` | Extended profile data |
| `user_sessions` | Client session bookkeeping |
| `device_tokens` | FCM registration tokens, one row per device |
| `app_updates` | Minimum/forced version gate for mobile releases |

### Listings (the core discovery product)

| Table | Purpose |
| --- | --- |
| `public.listings` | Business/property/service/vehicle listings |
| `listing_reviews` | Star ratings and written reviews |
| `home_sections` | Admin-configurable home screen sections |
| `banners` | Carousel banners |

Admin lifecycle of a listing is driven by RPCs, not client writes:
`renew_listing`, `renew_listing_for_owner`, `admin_set_expiry`,
`admin_bulk_renew`, `check_expiry_reminders`, `set_activated_at_on_approval`.

### Grocery

| Table | Purpose |
| --- | --- |
| `grocery_shops` | Stores |
| `grocery_categories`, `grocery_subcategories` | Catalogue taxonomy |
| `grocery_products` | Store product list and pricing (incl. MRP / discount) |
| `grocery_catalog_items` | Normalised catalogue items |
| `grocery_orders` | Order header: totals, status, payment state |
| `grocery_order_items` | Order lines; MRP is set by `fn_grocery_order_item_mrp` |
| `grocery_order_status_history` | Append-only status audit trail |
| `grocery_delivery_details` | Address and delivery slot per order |
| `grocery_list_requests` | Customer "send list" requests to a store |
| `grocery_support_requests` | In-app support tickets |
| `grocery_push_log` | Push dispatch log |
| `grocery_config` | Per-store operational config, e.g. minimum order |

### Events and tickets

| Table | Purpose |
| --- | --- |
| `public.events` | Event listings |
| `public.event_ticket_types` | Ticket tiers per event |
| `public.bookings`, `public.booking_items` | Ticket bookings |
| `public.tickets` | Issued tickets with QR payloads |
| `public.ticket_scan_logs` | Scan/entry audit trail |
| `public.event_payment_settings` | Which events allow online payment |

### Analytics, notifications, community

| Table | Purpose |
| --- | --- |
| `contact_events` | Contact-analytics funnel (profile view → call/WhatsApp) |
| `notifications`, `notification_pool` | In-app notification delivery |
| `auto_push_log` | Scheduled-push audit log |
| `expiry_notifications` | Renewal reminder queue |
| `suggestions`, `suggestion_votes` | Community feature requests |

---

## Row Level Security

**RLS is the authorization boundary.** The client ships only publishable values
(`SUPABASE_ANON_KEY`, `RAZORPAY_KEY_ID`); the service-role key never leaves the
server. Any data a client can reach is reachable *because a policy allows it*.

The rules that matter:

- Anything that must be trusted — placing an order, advancing an order's
  status, confirming a payment — is a **Postgres function**, not client code.
  The client calls an RPC; it does not `UPDATE` the row.
- Admin privilege is derived from `public.profiles.role` through
  `public.is_admin()`, never from a client-supplied flag.
- Service-role policies (`auth.role() = 'service_role'`) exist for the Edge
  Functions and bypass RLS by design. They are the reason the service-role key
  is server-only.

Watch for **recursive policies**: a policy on `grocery_shops` that subqueries
`grocery_shops` re-enters the policy and fails at runtime. Migration
`026_grocery_store_policy_recursion_fix.sql` exists because of this; use
`SECURITY DEFINER` helper functions to break the cycle.

When adding a table, enable RLS and write explicit policies in the same
migration. A table with RLS enabled and no policy is invisible; a table with RLS
disabled and no policy is world-readable.

---

## Storage buckets

Created by `008_storage_buckets_setup.sql` and `015_grocery_products_bucket.sql`.
All are public-read; writes require an authenticated user.

| Bucket | Contents |
| --- | --- |
| `listings` | Listing photos |
| `grocery-lists` | Customer-submitted shopping lists |
| `grocery-products` | Grocery product images |

Policies are per-bucket on `storage.objects` for `INSERT`, `UPDATE`, `DELETE`
(authenticated) and `SELECT` (public read). A `storage.buckets` SELECT policy is
also required for the `storage.list()` calls the app makes.

---

## RPCs

Anything a client should not be able to do by writing rows directly.

### Listings and moderation

| RPC | Role |
| --- | --- |
| `search_listings` | Filtered, paged listing search |
| `increment_views` | View counter |
| `refresh_listing_rating` / `trg_refresh_listing_rating` | Keep denormalised rating in sync |
| `delete_review` | Admin-only review removal |
| `get_user_stats` | Admin dashboard counts |
| `set_activated_at_on_approval` | Stamps activation time on approval |

### Renewal and expiry

`renew_listing`, `renew_listing_for_owner`, `admin_set_expiry`,
`admin_bulk_renew`, `check_expiry_reminders`, `fn_listing_notify`.

`renew_listing_for_owner` is the self-service path and is the reason a user can
extend their own listing without an admin write.

### Grocery ordering

| RPC | Role |
| --- | --- |
| `grocery_place_order` | Creates the order; enforces minimum order and stock |
| `grocery_advance_status`, `grocery_advance_status_core` | Status machine, role-gated |
| `grocery_record_history` | Appends to `grocery_order_status_history` |
| `grocery_customer_cancel` | Customer-initiated cancellation |
| `grocery_customer_confirm` | Customer confirms fulfilment |
| `grocery_customer_edit` | Customer edits an order before dispatch |
| `grocery_confirm_online_payment` | Marks payment after Razorpay verification |
| `fn_grocery_order_item_mrp` | Computes line MRP / discount |
| `fn_sync_grocery_catalog` | Reconciles a store's catalogue |
| `grocery_review_items` | Post-delivery review |
| `grocery_distance_km` | Delivery-distance calculation |
| `grocery_notify`, `grocery_push`, `grocery_staff_recipients` | Notification fan-out |
| `grocery_support_request` | Raises a support ticket |
| `fn_list_request_notify` | Notifies the store about a submitted list |

The status machine in `grocery_advance_status_core` is the authoritative
transition table. Adding a status means editing the core function in a **new**
migration, not the client.

### Identity

`handle_new_user` — trigger function that provisions `public.profiles` on
signup.

---

## Triggers

- `handle_new_user` on `auth.users` → creates the profile row.
- `trg_refresh_listing_rating` on review writes → recomputes the listing's
  aggregate rating.

Anything that must stay consistent should be a trigger or an RPC, because a
client that forgets to call it will eventually write inconsistent data.

---

## Conventions

| Thing | Convention |
| --- | --- |
| Table names | `snake_case`, plural |
| Primary key | `id uuid` default `gen_random_uuid()` |
| Timestamps | `created_at`, `updated_at` (both `timestamptz`) |
| Money | `numeric`, never `float` |
| Status values | lowercase `snake_case` text, constrained by `CHECK` |
| Soft deletes | `deleted_at timestamptz` where history matters |
| Enums | Prefer a `CHECK` constraint over a Postgres `ENUM` — adding a value to an `ENUM` cannot run inside a transaction |

New migrations continue the numbering — the next file is `030_*.sql`. Name it
after the change (`030_grocery_min_order_setup.sql`), never `fix.sql` or
`temp.sql`.
