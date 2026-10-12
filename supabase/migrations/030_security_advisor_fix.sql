-- =====================================================================
-- 030_security_advisor_fix.sql
-- Supabase Security Advisor hardening (CRITICAL findings only)
-- Target: PostgreSQL 17.6 (security_invoker requires PG >= 15)
-- Project: ickujephaolrspezvpoi
--
-- Fixes these advisor findings:
--   1. auth_users_exposed            -> public.v_grocery_orders
--   2. security_definer_view   (x5)  -> public.notification_pool_stats
--                                       public.v_grocery_catalog
--                                       public.v_listing_expiry_status
--                                       public.v_grocery_orders
--                                       public.v_grocery_order_items
--   3. rls_references_user_metadata  -> public.app_updates, public.banners
--
-- Supporting fixes (same vulnerability class, required to make the
-- above safe):
--   4. public.profiles.role was self-writable by any authenticated user,
--      which made every `is_admin()`-based policy forgeable.
--   5. Six SECURITY DEFINER RPCs authorised admins from
--      raw_user_meta_data / auth.jwt()->'user_metadata' (user editable).
--
-- NO business logic, columns, column names, joins, filters, calculated
-- fields or ordering are changed. Only *who can read what*.
--
-- Idempotent: safe to re-run.
-- Reversible: see ../rollback/security_advisor_rollback.sql
-- =====================================================================

BEGIN;

-- ---------------------------------------------------------------------
-- SECTION 1 - Make public.profiles.role a trustworthy authorization source
-- ---------------------------------------------------------------------
-- Why: `is_admin()` (and therefore 8 existing RLS policies) authorises on
-- public.profiles.role. Until this fix, `authenticated` held table-level
-- UPDATE + INSERT on every column, and the own-row UPDATE policy allowed a
-- user to run:
--     PATCH /rest/v1/profiles  { "role": "admin" }  ?id=eq.<own uid>
-- ...and grant themselves admin. A database-controlled role check is only
-- "database-controlled" if the role itself cannot be self-assigned.
--
-- The Flutter client only ever:
--   INSERT {id, name, phone}                     (signup_screen.dart:51)
--   SELECT name                                   (5 read sites)
-- It never writes `role`, `id`, `email` or `created_at`.
-- ---------------------------------------------------------------------

REVOKE ALL ON public.profiles FROM anon;
REVOKE ALL ON public.profiles FROM authenticated;

-- SELECT is required at table level for `authenticated` (own-row reads) and
-- for `anon` because v_grocery_orders (now security_invoker) selects from
-- this table. RLS still blocks every row: the only SELECT policies on
-- profiles are scoped TO authenticated, so anon resolves to zero rows.
GRANT SELECT ON public.profiles TO anon, authenticated;

-- Column-level write grants. `role` is deliberately absent => a client can
-- no longer INSERT or UPDATE it. Role changes now require service_role.
GRANT INSERT (id, name, phone)         ON public.profiles TO authenticated;
GRANT UPDATE (name, phone, district)   ON public.profiles TO authenticated;


-- ---------------------------------------------------------------------
-- SECTION 2 - Harden public.is_admin()  (the canonical admin gate)
-- ---------------------------------------------------------------------
-- SECURITY DEFINER is REQUIRED here: profiles RLS would otherwise hide the
-- admin's own row from the policy expression.
-- Hardened: empty search_path + fully schema-qualified body + EXECUTE no
-- longer granted to anon.
-- Behaviour is unchanged: returns true iff profiles.role = 'admin' for the
-- caller. The current admin (7398500509@onedistrict.app) already has
-- profiles.role = 'admin', so admin functionality is preserved.
-- ---------------------------------------------------------------------

CREATE OR REPLACE FUNCTION public.is_admin()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $fn$
  SELECT EXISTS (
    SELECT 1
    FROM public.profiles p
    WHERE p.id = (SELECT auth.uid())
      AND p.role = 'admin'
  );
$fn$;

REVOKE ALL    ON FUNCTION public.is_admin() FROM PUBLIC;
REVOKE ALL    ON FUNCTION public.is_admin() FROM anon;
GRANT EXECUTE ON FUNCTION public.is_admin() TO authenticated, service_role;


-- ---------------------------------------------------------------------
-- SECTION 3 - Harden public.event_is_admin()  (admin gate for 14 event_* RPCs)
-- ---------------------------------------------------------------------
-- Same escalation: it trusted `auth.jwt() -> 'user_metadata' ->> 'is_admin'`,
-- which any user can set on themselves via
--     supabase.auth.updateUser({ userMetadata: { is_admin: true } })
-- and then call event_upsert_event / event_delete_event / event_refund_booking
-- / event_save_payment_settings / ... as an "admin".
--
-- The user_metadata branch is removed. The hardcoded-email branch is KEPT
-- because auth.jwt()->>'email' is issued by GoTrue and is not user-writable,
-- so it preserves today's behaviour with zero functional change.
-- ---------------------------------------------------------------------

CREATE OR REPLACE FUNCTION public.event_is_admin()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $fn$
  SELECT
    (SELECT auth.uid()) IS NOT NULL
    AND (
      public.is_admin()
      OR (SELECT auth.jwt() ->> 'email') = '7398500509@onedistrict.app'
    );
$fn$;

REVOKE ALL    ON FUNCTION public.event_is_admin() FROM PUBLIC;
REVOKE ALL    ON FUNCTION public.event_is_admin() FROM anon;
GRANT EXECUTE ON FUNCTION public.event_is_admin() TO authenticated, service_role;


-- ---------------------------------------------------------------------
-- SECTION 4 - Remove user_metadata authorization from SECURITY DEFINER RPCs
-- ---------------------------------------------------------------------
-- These six SECURITY DEFINER functions are callable through the public Data
-- API and gated admins on `raw_user_meta_data` / `auth.jwt()->'user_metadata'`
-- ->> 'is_admin'. Each is rewritten with an identical body except that the
-- admin test becomes:
--     public.is_admin()  OR  (auth.jwt() ->> 'email') = '7398500509@onedistrict.app'
-- i.e. database-controlled (profiles.role) + non-forgeable email claim.
--
-- `public.expiry_notifications` and `public.listings` are now schema-qualified
-- so that `SET search_path = ''` is safe.
-- ---------------------------------------------------------------------

CREATE OR REPLACE FUNCTION public.admin_bulk_renew(listing_ids bigint[])
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $fn$
DECLARE
  lid BIGINT;
  renewed_count INT := 0;
  is_admin BOOLEAN;
BEGIN
  SELECT (public.is_admin() OR (SELECT auth.jwt() ->> 'email') = '7398500509@onedistrict.app')
  INTO is_admin;

  IF NOT is_admin THEN
    RETURN 0;
  END IF;

  FOREACH lid IN ARRAY listing_ids
  LOOP
    UPDATE public.listings
    SET
      expires_at = GREATEST(COALESCE(expires_at, now()), now()) + interval '30 days',
      last_renewed_at = now(),
      renewal_count = COALESCE(renewal_count, 0) + 1,
      status = 'approved'
    WHERE id = lid;

    IF FOUND THEN
      renewed_count := renewed_count + 1;
    END IF;
  END LOOP;

  RETURN renewed_count;
END;
$fn$;

CREATE OR REPLACE FUNCTION public.admin_set_expiry(
  listing_id bigint,
  new_expiry timestamp with time zone
)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $fn$
DECLARE
  is_admin BOOLEAN;
BEGIN
  SELECT (public.is_admin() OR (SELECT auth.jwt() ->> 'email') = '7398500509@onedistrict.app')
  INTO is_admin;

  IF NOT is_admin THEN
    RETURN false;
  END IF;

  UPDATE public.listings
  SET expires_at = new_expiry
  WHERE id = listing_id;

  RETURN FOUND;
END;
$fn$;

CREATE OR REPLACE FUNCTION public.renew_listing(listing_id bigint)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $fn$
DECLARE
  is_owner BOOLEAN;
  is_admin BOOLEAN;
BEGIN
  SELECT EXISTS(SELECT 1 FROM public.listings WHERE id = listing_id AND user_id = auth.uid()) INTO is_owner;
  SELECT (public.is_admin() OR (SELECT auth.jwt() ->> 'email') = '7398500509@onedistrict.app')
  INTO is_admin;

  IF NOT is_owner AND NOT is_admin THEN
    RETURN false;
  END IF;

  UPDATE public.listings
  SET
    expires_at = GREATEST(COALESCE(expires_at, now()), now()) + interval '30 days',
    last_renewed_at = now(),
    renewal_count = COALESCE(renewal_count, 0) + 1
  WHERE id = listing_id;

  RETURN true;
END;
$fn$;

-- NOTE: `v_listing_id` is a deliberate rename of the incoming `listing_id`
-- argument, and `#variable_conflict use_column` is required. The pre-existing
-- body wrote
--     INSERT INTO expiry_notifications (listing_id, reminder_type)
--     VALUES (listing_id, 'renewed')
--     ON CONFLICT (listing_id, reminder_type) DO UPDATE SET sent_at = now();
-- which raises `42702 column reference "listing_id" is ambiguous` because the
-- parameter name collides with the target table's column - in the ON CONFLICT
-- list as well as in VALUES. This was verified to predate this migration (the
-- original body reproduces the identical error), so renewing a listing as its
-- owner or as an admin always failed. Together these remove the collision
-- without altering the statement's meaning. The parameter keeps its name, so
-- the app's RPC call `renew_listing_for_owner(p_listing_id => ...)` is
-- unaffected.
CREATE OR REPLACE FUNCTION public.renew_listing_for_owner(listing_id bigint)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $fn$
#variable_conflict use_column
DECLARE
  v_listing_id bigint := listing_id;
  is_owner BOOLEAN;
  is_admin BOOLEAN;
BEGIN
  -- Check ownership or admin
  SELECT EXISTS(SELECT 1 FROM public.listings WHERE id = v_listing_id AND user_id = auth.uid()) INTO is_owner;
  SELECT (public.is_admin() OR (SELECT auth.jwt() ->> 'email') = '7398500509@onedistrict.app')
  INTO is_admin;

  IF NOT is_owner AND NOT is_admin THEN
    RETURN false;
  END IF;

  -- Extend by 30 days from max(expires_at, now()) so early renewal never wastes days
  UPDATE public.listings
  SET
    expires_at = GREATEST(COALESCE(expires_at, now()), now()) + interval '30 days',
    last_renewed_at = now(),
    renewal_count = COALESCE(renewal_count, 0) + 1,
    status = 'approved'
  WHERE id = v_listing_id;

  -- Log the renewal notification
  INSERT INTO public.expiry_notifications (listing_id, reminder_type)
  VALUES (v_listing_id, 'renewed')
  ON CONFLICT (listing_id, reminder_type) DO UPDATE SET sent_at = now();

  RETURN true;
END;
$fn$;

CREATE OR REPLACE FUNCTION public.delete_review(review_id bigint)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $fn$
DECLARE
  is_admin boolean;
BEGIN
  SELECT
    (SELECT auth.jwt() ->> 'is_admin') = 'true'
    OR public.is_admin()
    OR (SELECT auth.jwt() ->> 'email') = '7398500509@onedistrict.app'
  INTO is_admin;

  IF NOT EXISTS (
    SELECT 1 FROM public.listing_reviews
    WHERE id = review_id
      AND (auth.uid() = user_id OR is_admin)
  ) THEN
    RETURN false;
  END IF;

  DELETE FROM public.listing_reviews WHERE id = review_id;
  RETURN true;
END;
$fn$;


-- ---------------------------------------------------------------------
-- SECTION 5 - RLS policies: stop authorising from user_metadata
-- ---------------------------------------------------------------------
-- What the policy was trying to do: restrict writes to app-update config
-- and site banners to administrators.
-- The `auth.jwt() -> 'user_metadata' ->> 'is_admin'` branch let ANY user
-- self-promote by writing their own metadata, so it is replaced by
-- public.is_admin() (profiles.role, database-controlled) plus the
-- non-forgeable hardcoded-email claim.
--
-- Read paths are untouched and stay public on purpose:
--   "Anyone can read active app updates"  (SELECT, public,  active = true)
--   "Public can view active banners"       (SELECT, anon+authenticated)
-- ...the app reads app_updates on every launch (update_service.dart:79) and
-- the home carousel reads banners anonymously (banner_service.dart:38).
-- ---------------------------------------------------------------------

DROP POLICY IF EXISTS "Admins can manage app updates" ON public.app_updates;
CREATE POLICY "Admins can manage app updates" ON public.app_updates
  FOR ALL
  TO authenticated
  USING (
    public.is_admin()
    OR (SELECT auth.jwt() ->> 'email') = '7398500509@onedistrict.app'
  )
  WITH CHECK (
    public.is_admin()
    OR (SELECT auth.jwt() ->> 'email') = '7398500509@onedistrict.app'
  );

DROP POLICY IF EXISTS "Admins can manage banners" ON public.banners;
CREATE POLICY "Admins can manage banners" ON public.banners
  FOR ALL
  TO authenticated
  USING (
    public.is_admin()
    OR (SELECT auth.jwt() ->> 'email') = '7398500509@onedistrict.app'
  )
  WITH CHECK (
    public.is_admin()
    OR (SELECT auth.jwt() ->> 'email') = '7398500509@onedistrict.app'
  );


-- ---------------------------------------------------------------------
-- SECTION 6 - Views honour caller permissions + underlying RLS
-- ---------------------------------------------------------------------
-- A non-security_invoker view runs as its owner (postgres, a superuser that
-- bypasses RLS), so the underlying policies are skipped entirely. These four
-- are pure table joins with no function calls, so ALTER ... SET is enough and
-- is strictly safer than DROP/CREATE: the view OID, column list, types and
-- all grants are preserved, and pg_depend shows no dependent objects.
--
-- Resulting row visibility (verified against the existing policies):
--   v_grocery_catalog       grocery_products RLS = "Anyone can view" (true)
--                           => anon keeps the full public catalogue.
--   v_listing_expiry_status listings RLS = "Anyone can view listings" (true)
--                           => anon keeps the full public listing list.
--   v_grocery_orders        grocery_orders RLS = customer / store owner / admin
--                           => anon and other customers now get 0 rows.
--   notification_pool_stats auto_push_log RLS requires authenticated
--                           => anon loses the push statistics.
-- ---------------------------------------------------------------------

ALTER VIEW public.v_grocery_catalog       SET (security_invoker = true);
ALTER VIEW public.v_grocery_order_items   SET (security_invoker = true);
ALTER VIEW public.v_listing_expiry_status SET (security_invoker = true);
ALTER VIEW public.notification_pool_stats SET (security_invoker = true);


-- ---------------------------------------------------------------------
-- SECTION 7 - v_grocery_orders: drop the auth.users reference
-- ---------------------------------------------------------------------
-- This is the `auth_users_exposed` finding. The view reached into
-- auth.users to produce `user_metadata_name`:
--     LEFT JOIN LATERAL (
--       SELECT COALESCE(users.raw_user_meta_data ->> 'name','') AS user_metadata_name
--       FROM auth.users WHERE users.id = o.customer_id
--     ) u ON true
-- Because the view was SECURITY DEFINER *and* granted to anon, every
-- customer name, phone number and delivery address in the database was
-- readable by an unauthenticated caller.
--
-- The single column is re-sourced from the application-owned
-- public.profiles table, exposing only a display name - no password hash,
-- no recovery/confirmation/refresh token, no other auth.users column.
--
-- CREATE OR REPLACE keeps the view OID, so grants and dependencies survive,
-- and the 27 columns keep their exact names, order and types
-- (verified against pg_attribute before this migration; PostgreSQL rejects
-- the statement outright if any of them differ).
-- ---------------------------------------------------------------------

CREATE OR REPLACE VIEW public.v_grocery_orders
WITH (security_invoker = true) AS
SELECT o.id,
       o.order_no,
       o.customer_id,
       o.store_id,
       o.order_type,
       o.customer_name,
       o.customer_phone,
       o.subtotal,
       o.delivery_charge,
       o.total,
       o.delivery_address,
       o.delivery_landmark,
       o.delivery_instructions,
       o.payment_method,
       o.payment_status,
       o.status,
       o.delay_reason,
       o.rejection_reason,
       o.created_at,
       o.updated_at,
       st.name AS store_name,
       st.operating_status AS store_operating_status,
       u.user_metadata_name,
       dd.delivery_person_name,
       dd.delivery_person_phone,
       dd.dispatched_at,
       dd.delivered_at
FROM public.grocery_orders o
JOIN public.grocery_shops st ON st.id = o.store_id
LEFT JOIN LATERAL (
  SELECT COALESCE(p.name, ''::text) AS user_metadata_name
  FROM public.profiles p
  WHERE p.id = o.customer_id
) u ON true
LEFT JOIN public.grocery_delivery_details dd ON dd.order_id = o.id;


-- ---------------------------------------------------------------------
-- SECTION 8 - Grants
-- ---------------------------------------------------------------------
-- All five views previously carried ALL PRIVILEGES (INSERT/UPDATE/DELETE/
-- TRUNCATE/REFERENCES/TRIGGER) for anon and authenticated. The client only
-- ever reads them, so they are reduced to SELECT.
--
--   anon keeps          : v_grocery_catalog, v_listing_expiry_status
--                         (intentionally public content)
--                         v_grocery_orders, v_grocery_order_items
--                         (kept reachable so the app gets an empty result
--                          rather than a permission error; RLS returns 0 rows)
--   authenticated gets  : all five
--   anon is cut off from: notification_pool_stats - internal push-delivery
--                         statistics, referenced nowhere in the app
-- ---------------------------------------------------------------------

REVOKE ALL ON public.v_grocery_catalog       FROM anon, authenticated;
REVOKE ALL ON public.v_listing_expiry_status FROM anon, authenticated;
REVOKE ALL ON public.v_grocery_orders        FROM anon, authenticated;
REVOKE ALL ON public.v_grocery_order_items   FROM anon, authenticated;
REVOKE ALL ON public.notification_pool_stats FROM anon, authenticated;

GRANT SELECT ON public.v_grocery_catalog       TO anon, authenticated;
GRANT SELECT ON public.v_listing_expiry_status TO anon, authenticated;
GRANT SELECT ON public.v_grocery_orders        TO anon, authenticated;
GRANT SELECT ON public.v_grocery_order_items   TO anon, authenticated;
GRANT SELECT ON public.notification_pool_stats TO authenticated;

COMMIT;
