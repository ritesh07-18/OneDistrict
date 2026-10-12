# API

Every network call OneDistrict makes. There is no custom backend — the client
talks to Supabase directly, and the only server-side code is seven Edge
Functions.

- [The three surfaces](#the-three-surfaces)
- [Which surface to use](#which-surface-to-use)
- [Edge Functions](#edge-functions)
- [Payments in detail](#payments-in-detail)
- [RPC reference](#rpc-reference)
- [Views the client reads](#views-the-client-reads)
- [Error handling](#error-handling)
- [Adding a new call](#adding-a-new-call)

---

## The three surfaces

| Surface | Reached via | Use it for |
| --- | --- | --- |
| **PostgREST** | `supabase.from('table')` | Reading and writing rows that RLS already permits |
| **RPC** | `supabase.rpc('fn', params)` | Anything that must be trusted, transactional, or role-checked in the database |
| **Edge Functions** | `supabase.functions.invoke('fn', body:)` | Work that needs a server-only secret (Razorpay secret, FCM service account) |

There is no fourth option. If you find yourself wanting an application server,
the answer is almost always an RPC or an Edge Function.

---

## Which surface to use

- **Read a list the user is allowed to see** → `from('table').select()`. RLS
  does the filtering; do not filter by hand in Dart.
- **Read across joins** → `from('table').select('..., related(*)')`.
- **Write a row the user owns** → `from('table').insert/update` with an
  `.eq('id', …)` filter. RLS blocks the rest.
- **Change a status, place an order, take money, renew, or anything an admin
  does** → **RPC.** Never `update` these tables from the client.
- **Need a server-only secret** → Edge Function.

The rule that matters: *anything that must be trusted is a Postgres function,
not client code.* A client can be modified by its user; a policy or an RPC
cannot.

---

## Edge Functions

Seven functions in `supabase/functions/`, all Deno, all invoked as
`supabase.functions.invoke(name, body: {...})`.

| Function | Caller | Purpose |
| --- | --- | --- |
| `razorpay-create-order` | `RazorpayService.createOrder` | Create a Razorpay order for a pending event booking |
| `razorpay-verify` | `RazorpayService.verifyAndConfirm` | Verify the payment signature, then confirm the booking |
| `grocery-create-order` | `RazorpayService.createGroceryOrder` | Create a Razorpay order for a pending grocery order |
| `grocery-verify` | `RazorpayService.verifyGroceryAndConfirm` | Verify the signature, then mark the grocery order paid |
| `send-notification` | `notification_center_screen.dart` | Send a push notification to a user or a segment |
| `order-push-notify` | DB trigger / order flow | Push notification when an order changes |
| `auto-push-notifications` | Scheduled (cron) | Daily expiry / renewal reminders |

### Required secrets

Set as Supabase Edge Function secrets — never in `.env`, never in git:

| Secret | Needed by |
| --- | --- |
| `SUPABASE_URL`, `SUPABASE_ANON_KEY` | all |
| `SUPABASE_SERVICE_ROLE_KEY` | all (bypasses RLS) |
| `RAZORPAY_KEY_SECRET` | the four payment functions |
| `FCM_SERVICE_ACCOUNT` | the three notification functions |

`RAZORPAY_KEY_ID` is the **publishable** key id and lives in `.env`; it is the
only Razorpay value the client ever sees. See
[`docs/deployment/README.md`](../deployment/README.md) for how to set secrets.

### Body contracts

`razorpay-create-order`
```jsonc
{ "booking_id": "<uuid>" }
// → { "order_id": "order_xxx", "amount": <paise>, "currency": "INR", ... }
```

`razorpay-verify`
```jsonc
{ "booking_id": "…", "razorpay_order_id": "order_…",
  "razorpay_payment_id": "pay_…", "razorpay_signature": "…" }
```

`grocery-create-order`
```jsonc
{ "order_id": "<grocery order uuid>" }
// → { "order_id": "order_xxx", "amount": <paise>, "currency": "INR", ... }
```

`grocery-verify`
```jsonc
{ "razorpay_order_id": "order_…", "razorpay_payment_id": "pay_…",
  "razorpay_signature": "…" }
```

`send-notification`
```jsonc
{ "title": "…", "body": "…" }            // to the caller
{ "title": "…", "user_ids": ["…"] }     // to a segment
```

Amounts are always **paise integers** on the wire. Rupee values are formatted
for display only, in `lib/features/grocery/widgets/grocery_price_text.dart` and
`lib/features/events/`.

---

## Payments in detail

The full flow, for both events and grocery. It is deliberately split so the
Razorpay **secret** never reaches the client.

```
client                      Edge Function                Postgres
  |                              |                          |
  |-- createOrder(bookingId) --->|                          |
  |                              |-- create Razorpay order ->|  (secret used here)
  |<-- order_id, amount_paise ---|                          |
  |                              |                          |
  |  [user pays in Razorpay sheet]                          |
  |                              |                          |
  |-- verify(signature) ------->|                          |
  |                              |-- verify HMAC signature  |
  |                              |-- confirm booking ------->|  writes via service_role
  |<-- ok ----------------------|                          |
```

Rules that must not be relaxed:

1. **The amount is decided server-side.** The function reads the total from the
   booking/order row. A client-supplied amount is never trusted.
2. **Online payment is opt-in per event** via `public.event_payment_settings`.
   A function that is not enabled returns `GATEWAY_NOT_ENABLED` rather than
   silently taking money.
3. **`razorpay-verify` is idempotent.** A retried verification of an already
   confirmed payment returns `ALREADY_PROCESSED`, not an error the user sees.
4. **Payment state and booking state are confirmed in the same server-side
   step**, so a crash between them cannot leave a paid-but-unconfirmed booking.
5. The webhook is the source of truth for settlement; this client-side verify
   is the fast path.

---

## RPC reference

Every `.rpc(...)` call site in `lib/`. The migration column lists every file that
defines it — a function redefined later supersedes the earlier body, and the
**last** entry is the live definition. Anything marked **⚠ missing** was called
from Dart with no migration at all; all four are now in
`031_missing_rpcs_setup.sql`.

### Auth

| RPC | Params | Migration | Notes |
| --- | --- | --- | --- |
| `check_phone_exists` | `p_phone` | `031` ⚠ | Pre-login existence check. Callable by `anon` — a deliberate, narrow enumeration oracle |

### Listings

| RPC | Params | Migration |
| --- | --- | --- |
| `search_listings` | filters, paging | `001` |
| `increment_views` | listing id | `001` |
| `get_user_stats` | — | `001` |
| `refresh_listing_rating` | listing id | `001` → `002` |
| `delete_review` | review id | `001` → `002` → hardened `030` |
| `renew_listing` | listing id, days | `001` → `012` → hardened `030` |
| `renew_listing_for_owner` | listing id, days | `012` → hardened `030` |
| `admin_set_expiry` | listing id, date | `012` → hardened `030` |
| `admin_bulk_renew` | listing ids, days | `012` → hardened `030` |
| `check_expiry_reminders` | — | `012` |
| `admin_reset_password` | — | `006` |

### Grocery

| RPC | Params | Migration | Notes |
| --- | --- | --- | --- |
| `grocery_place_order` | store, items | `014` → `026` → `028` | Enforces minimum order and stock |
| `grocery_advance_status` | order, status | `014` → `022` → `023` → `028` | Thin wrapper; delegates to the core |
| `grocery_advance_status_core` | order, status | `028` | The authoritative transition machine |
| `grocery_record_history` | order, status | `014` | Appends to the status history table |
| `grocery_customer_cancel` | order | `014` → `028` | Customer-side actions |
| `grocery_customer_confirm` | order | `014` → `028` | |
| `grocery_customer_edit` | order, items | `014` → `028` | |
| `grocery_confirm_online_payment` | order | `014` → `028` | After Razorpay verification |
| `grocery_review_items` | order | `014` → `028` | |
| `grocery_support_request` | order, text | `014` → `028` | |
| `fn_grocery_order_item_mrp` | line items | `029` | Computes MRP / discount |
| `fn_sync_grocery_catalog` | store | `020` → `029` | |
| `grocery_notify` | event, user, order | `014` → `022` → `023` | Notification fan-out |
| `grocery_push` | — | `022` → `023` | |
| `grocery_staff_recipients` | store | `014` | |
| `grocery_distance_km` | addresses | `014` | |
| `fn_list_request_notify` | list request | `016` | Notifies the store about a submitted shopping list |

### Grocery admin (store vendors)

| RPC | Params | Migration | Consumed by |
| --- | --- | --- | --- |
| `admin_store_vendors` | — | `031` ⚠ | `store_vendors_admin_screen.dart` |
| `admin_search_users` | `p_query` | `031` ⚠ | vendor picker dialog |
| `admin_assign_store_owner` | `p_store_id`, `p_owner_id` | `031` ⚠ | assign / clear vendor |

`p_owner_id` is nullable — `null` clears the vendor.

### Events

Twenty `event_*` RPCs defined in `021_events_tickets_setup.sql`
(`event_upsert_event`, `event_delete_event`, `event_save_payment_settings`,
`event_refund_booking`, booking and ticket management, scan logging, …). They
authorize through `public.event_is_admin()`, hardened in
`030_security_advisor_fix.sql`.

### Client-side table reads

`.from(...)` targets, in use: `listings`, `properties`, `profiles`,
`user_profiles`, `user_sessions`, `device_tokens`, `app_updates`, `banners`,
`home_sections`, `listing_reviews`, `contact_events`, `notifications`,
`notification_pool`, `auto_push_log`, `suggestions`, `suggestion_votes`,
`grocery_shops`, `grocery_categories`, `grocery_products`,
`grocery_catalog_items`, `grocery_orders`, `grocery_order_items`,
`grocery_order_status_history`, `grocery_delivery_details`,
`grocery_list_requests`, `grocery_support_requests`, `grocery_config`,
`events`, `event_ticket_types`, `event_payment_settings`, `bookings`,
`booking_items`, `tickets`.

---

## Views the client reads

| View | Migration | Purpose |
| --- | --- | --- |
| `v_grocery_orders` | `014`, hardened in `030` | Order header joined with store and customer, RLS-filtered |
| `v_grocery_order_items` | `014` | Order lines with product snapshots |
| `v_grocery_catalog` | `020` | Normalised catalogue for search |
| `v_listing_expiry_status` | `012` | Listing expiry state for dashboards |
| `v_suggestions` | `007` | Suggestions with vote totals |
| `notification_pool_stats` | `004` | Delivery counters for the admin view |

A view is the right tool when the client needs a *read* that spans several
tables with joins and RLS applied consistently. `v_grocery_orders` is
`security_invoker`, so the caller's own RLS policies decide which orders it can
see — that is why it can read `public.profiles` while a direct client query
cannot.

---

## Error handling

Supabase surfaces failures as exceptions. The pattern used in this codebase:

```dart
try {
  await Supabase.instance.client.rpc('…');
} on FunctionException catch (e) {   // Edge Function returned non-2xx
  // e.details carries the JSON error body: { "error": "CODE" }
} on PostgrestException catch (e) {  // PostgREST / RPC failure
  // e.code is the Postgres error code, e.message the detail
}
```

Edge Functions return a **code**, not prose: `GATEWAY_NOT_ENABLED`,
`INVALID_PAYMENT_METHOD`, `ALREADY_PROCESSED`, `SIGNATURE_MISMATCH`,
`ORDER_MISMATCH`, `RAZORPAY_ORDER_FAILED`, `RAZORPAY_CREDENTIALS_NOT_CONFIGURED`.
`RazorpayException.message` maps each to a user-facing string
(`razorpay_service.dart:153`) — **add new codes there**, never surface a raw
Postgres message to a user.

Some functions append detail as `"CODE:detail"`; the client keeps only the
code (`razorpay_service.dart:126`) so server internals never leak into the UI.

---

## Adding a new call

1. **Reading rows the user may see** → `from('table').select(...)` and rely on
   RLS. No new server code.
2. **Anything trusted** → new numbered migration in `supabase/migrations/`,
   never edit an applied one. `SECURITY DEFINER` + `SET search_path = ''` +
   schema-qualified body + explicit `GRANT EXECUTE` — copy the pattern in
   `030_security_advisor_fix.sql`.
3. **Anything needing a secret** → new Edge Function, plus its secret in
   Supabase, plus a deploy.
4. Put the call in the owning feature's `services/` folder. Never in a
   `screens/` file.

After adding an RPC, re-run the audit that produced this page: every
`.rpc('x')` in `lib/` should have a matching `CREATE FUNCTION` in
`supabase/migrations/`. Four did not, which is why `031` exists.
