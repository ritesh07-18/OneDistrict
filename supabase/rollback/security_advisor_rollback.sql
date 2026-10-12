-- =====================================================================
-- security_advisor_rollback.sql  (reverts ../migrations/030_security_advisor_fix.sql)
-- Reverts ../migrations/030_security_advisor_fix.sql.
--
-- WARNING: this restores the vulnerable state that the Security Advisor
-- reported. Anonymous callers regain read access to every grocery order
-- (customer name, phone, delivery address) and to all order line items via
-- the SECURITY DEFINER views, and admin authorization once again trusts
-- user-editable user_metadata.
--
-- Only run this to undo the change, e.g. if application behaviour must be
-- restored to the pre-migration state while a fix is reworked.
-- =====================================================================

BEGIN;

-- ---------------------------------------------------------------------
-- 8. Restore the original (over-broad) view grants
-- ---------------------------------------------------------------------
GRANT ALL ON public.v_grocery_catalog       TO anon, authenticated;
GRANT ALL ON public.v_listing_expiry_status TO anon, authenticated;
GRANT ALL ON public.v_grocery_orders        TO anon, authenticated;
GRANT ALL ON public.v_grocery_order_items   TO anon, authenticated;
GRANT ALL ON public.notification_pool_stats TO anon, authenticated;

-- ---------------------------------------------------------------------
-- 7. Restore v_grocery_orders, including the auth.users exposure
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW public.v_grocery_orders AS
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
FROM grocery_orders o
JOIN grocery_shops st ON st.id = o.store_id
LEFT JOIN LATERAL (
  SELECT COALESCE(users.raw_user_meta_data ->> 'name'::text, ''::text) AS user_metadata_name
  FROM auth.users
  WHERE users.id = o.customer_id
) u ON true
LEFT JOIN grocery_delivery_details dd ON dd.order_id = o.id;

-- ---------------------------------------------------------------------
-- 6. Turn security_invoker back off
-- ---------------------------------------------------------------------
ALTER VIEW public.v_grocery_catalog       RESET (security_invoker);
ALTER VIEW public.v_grocery_order_items   RESET (security_invoker);
ALTER VIEW public.v_listing_expiry_status RESET (security_invoker);
ALTER VIEW public.notification_pool_stats RESET (security_invoker);
ALTER VIEW public.v_grocery_orders        RESET (security_invoker);

-- ---------------------------------------------------------------------
-- 5. Restore the user_metadata-based admin policies
-- ---------------------------------------------------------------------
DROP POLICY IF EXISTS "Admins can manage app updates" ON public.app_updates;
CREATE POLICY "Admins can manage app updates" ON public.app_updates
  FOR ALL
  TO public
  USING (
    (auth.role() = 'authenticated')
    AND (
      ((auth.jwt() ->> 'is_admin') = 'true')
      OR (((auth.jwt() -> 'user_metadata') ->> 'is_admin') = 'true')
      OR ((auth.jwt() ->> 'email') = '7398500509@onedistrict.app')
    )
  )
  WITH CHECK (
    (auth.role() = 'authenticated')
    AND (
      ((auth.jwt() ->> 'is_admin') = 'true')
      OR (((auth.jwt() -> 'user_metadata') ->> 'is_admin') = 'true')
      OR ((auth.jwt() ->> 'email') = '7398500509@onedistrict.app')
    )
  );

DROP POLICY IF EXISTS "Admins can manage banners" ON public.banners;
CREATE POLICY "Admins can manage banners" ON public.banners
  FOR ALL
  TO authenticated
  USING (
    ((auth.jwt() ->> 'is_admin') = 'true')
    OR (((auth.jwt() -> 'user_metadata') ->> 'is_admin') = 'true')
    OR ((auth.jwt() ->> 'email') = '7398500509@onedistrict.app')
  )
  WITH CHECK (
    ((auth.jwt() ->> 'is_admin') = 'true')
    OR (((auth.jwt() -> 'user_metadata') ->> 'is_admin') = 'true')
    OR ((auth.jwt() ->> 'email') = '7398500509@onedistrict.app')
  );

-- ---------------------------------------------------------------------
-- 4. Restore the user_metadata-based SECURITY DEFINER RPCs
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.admin_bulk_renew(listing_ids bigint[])
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
AS $fn$
DECLARE
  lid BIGINT;
  renewed_count INT := 0;
  is_admin BOOLEAN;
BEGIN
  SELECT EXISTS(
    SELECT 1 FROM auth.users
    WHERE id = auth.uid()
    AND (
      raw_user_meta_data ->> 'is_admin' = 'true'
      OR email = '7398500509@onedistrict.app'
    )
  ) INTO is_admin;

  IF NOT is_admin THEN
    RETURN 0;
  END IF;

  FOREACH lid IN ARRAY listing_ids
  LOOP
    UPDATE listings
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
AS $fn$
DECLARE
  is_admin BOOLEAN;
BEGIN
  SELECT EXISTS(
    SELECT 1 FROM auth.users
    WHERE id = auth.uid()
    AND (
      raw_user_meta_data ->> 'is_admin' = 'true'
      OR email = '7398500509@onedistrict.app'
    )
  ) INTO is_admin;

  IF NOT is_admin THEN
    RETURN false;
  END IF;

  UPDATE listings
  SET expires_at = new_expiry
  WHERE id = listing_id;

  RETURN FOUND;
END;
$fn$;

CREATE OR REPLACE FUNCTION public.renew_listing(listing_id bigint)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
AS $fn$
DECLARE
  is_owner BOOLEAN;
  is_admin BOOLEAN;
BEGIN
  SELECT EXISTS(SELECT 1 FROM listings WHERE id = listing_id AND user_id = auth.uid()) INTO is_owner;
  SELECT EXISTS(
    SELECT 1 FROM auth.users
    WHERE id = auth.uid()
    AND (
      raw_user_meta_data ->> 'is_admin' = 'true'
      OR email = '7398500509@onedistrict.app'
    )
  ) INTO is_admin;

  IF NOT is_owner AND NOT is_admin THEN
    RETURN false;
  END IF;

  UPDATE listings
  SET
    expires_at = GREATEST(COALESCE(expires_at, now()), now()) + interval '30 days',
    last_renewed_at = now(),
    renewal_count = COALESCE(renewal_count, 0) + 1
  WHERE id = listing_id;

  RETURN true;
END;
$fn$;

CREATE OR REPLACE FUNCTION public.renew_listing_for_owner(listing_id bigint)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
AS $fn$
DECLARE
  is_owner BOOLEAN;
  is_admin BOOLEAN;
BEGIN
  -- Check ownership or admin
  SELECT EXISTS(SELECT 1 FROM listings WHERE id = listing_id AND user_id = auth.uid()) INTO is_owner;
  SELECT EXISTS(
    SELECT 1 FROM auth.users
    WHERE id = auth.uid()
    AND (
      raw_user_meta_data ->> 'is_admin' = 'true'
      OR email = '7398500509@onedistrict.app'
    )
  ) INTO is_admin;

  IF NOT is_owner AND NOT is_admin THEN
    RETURN false;
  END IF;

  -- Extend by 30 days from max(expires_at, now()) so early renewal never wastes days
  UPDATE listings
  SET
    expires_at = GREATEST(COALESCE(expires_at, now()), now()) + interval '30 days',
    last_renewed_at = now(),
    renewal_count = COALESCE(renewal_count, 0) + 1,
    status = 'approved'
  WHERE id = listing_id;

  -- Log the renewal notification
  INSERT INTO expiry_notifications (listing_id, reminder_type)
  VALUES (listing_id, 'renewed')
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
    (auth.jwt() ->> 'is_admin' = 'true')
    OR (auth.jwt() -> 'user_metadata' ->> 'is_admin' = 'true')
    OR (auth.jwt() ->> 'email' = '7398500509@onedistrict.app')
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
-- 3. Restore public.event_is_admin()
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.event_is_admin()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path TO 'public'
AS $fn$
  SELECT
    auth.role() = 'authenticated'
    AND (
      auth.jwt() ->> 'is_admin' = 'true'
      OR auth.jwt() -> 'user_metadata' ->> 'is_admin' = 'true'
      OR auth.jwt() ->> 'email' = '7398500509@onedistrict.app'
    );
$fn$;

GRANT EXECUTE ON FUNCTION public.event_is_admin() TO anon, authenticated;

-- ---------------------------------------------------------------------
-- 2. Restore public.is_admin()
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.is_admin()
RETURNS boolean
LANGUAGE sql
SECURITY DEFINER
AS $fn$
  select coalesce(
    (
      select role = 'admin'
      from profiles
      where id = auth.uid()
      limit 1
    ),
    false
  );
$fn$;

GRANT EXECUTE ON FUNCTION public.is_admin() TO anon, authenticated;

-- ---------------------------------------------------------------------
-- 1. Restore the original blanket privileges on public.profiles
-- ---------------------------------------------------------------------
REVOKE ALL ON public.profiles FROM anon, authenticated;
GRANT ALL ON public.profiles TO anon, authenticated;

COMMIT;
