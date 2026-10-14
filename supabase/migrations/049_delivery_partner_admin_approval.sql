-- ============================================================
-- DELIVERY PARTNER ADMIN APPROVAL
--
-- Lets the in-house admin console (served at /founders) approve, suspend and
-- re-activate delivery partners. Partners register from the separate delivery
-- app into `public.delivery_partners` (migration 042) with `is_verified = false`
-- and are stuck on the "Account under review" screen until an admin verifies
-- them (`delivery_set_availability` / `delivery_accept_order` refuse an
-- unverified partner).
--
-- 1. Broaden the admin RLS policy from the raw JWT flags to the canonical
--    `public.event_is_admin()` helper so an admin whose privilege comes from
--    `public.profiles.role = 'admin'` can also list/read every partner, not
--    just the hardcoded admin email.
-- 2. `admin_set_partner_verification(id, verified, active)` — admin-only toggle.
-- 3. `admin_list_delivery_partners(filter)` — admin-only list for the console.
--
-- The existing `trg_delivery_partners_guard` trigger already blocks non-admins
-- from changing `is_verified` / `is_active`; these RPCs run as the function
-- owner and still require `event_is_admin()`, so the boundary is unchanged.
--
-- Idempotent + safe to re-run. Apply:
--   supabase db query --linked -f supabase/migrations/049_delivery_partner_admin_approval.sql
-- ============================================================

-- ---------------------------------------------------------------------------
-- 1. Admin RLS policy -> canonical helper
-- ---------------------------------------------------------------------------
DROP POLICY IF EXISTS "Admin manage partners" ON public.delivery_partners;
CREATE POLICY "Admin manage partners" ON public.delivery_partners
  FOR ALL
  USING (public.event_is_admin())
  WITH CHECK (public.event_is_admin());

-- ---------------------------------------------------------------------------
-- 2. Verify / suspend / reactivate
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.admin_set_partner_verification(
  p_partner_id bigint,
  p_verified boolean,
  p_active boolean DEFAULT true
) RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_row public.delivery_partners;
BEGIN
  IF NOT public.event_is_admin() THEN
    RAISE EXCEPTION 'UNAUTHORIZED';
  END IF;

  UPDATE public.delivery_partners
     SET is_verified = p_verified,
         is_active   = p_active,
         updated_at  = now()
   WHERE id = p_partner_id
   RETURNING * INTO v_row;

  IF v_row.id IS NULL THEN
    RAISE EXCEPTION 'PARTNER_NOT_FOUND';
  END IF;

  RETURN to_jsonb(v_row);
END $$;

REVOKE ALL    ON FUNCTION public.admin_set_partner_verification(bigint, boolean, boolean) FROM PUBLIC;
REVOKE ALL    ON FUNCTION public.admin_set_partner_verification(bigint, boolean, boolean) FROM anon;
GRANT  EXECUTE ON FUNCTION public.admin_set_partner_verification(bigint, boolean, boolean) TO authenticated, service_role;

-- ---------------------------------------------------------------------------
-- 3. Admin list (filter: all | pending | verified | suspended)
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.admin_list_delivery_partners(
  p_filter text DEFAULT 'all'
) RETURNS jsonb
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT COALESCE(jsonb_agg(to_jsonb(d) ORDER BY d.created_at DESC), '[]'::jsonb)
  FROM public.delivery_partners d
  WHERE public.event_is_admin()
    AND (
      p_filter = 'all'
      OR (p_filter = 'pending'   AND d.is_verified = false)
      OR (p_filter = 'verified'  AND d.is_verified = true)
      OR (p_filter = 'suspended' AND d.is_active  = false)
    );
$$;

REVOKE ALL    ON FUNCTION public.admin_list_delivery_partners(text) FROM PUBLIC;
REVOKE ALL    ON FUNCTION public.admin_list_delivery_partners(text) FROM anon;
GRANT  EXECUTE ON FUNCTION public.admin_list_delivery_partners(text) TO authenticated, service_role;
