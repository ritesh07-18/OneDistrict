-- ============================================================
-- DELIVERY PAYOUT — minimum floor + remove automatic free delivery
--
-- Two product decisions from the owner:
--   1. A delivery partner is paid AT LEAST ₹22 for any delivered order
--      (`payout_min_flat`), on top of migration 050's distance tiers:
--         <=4km -> 70% of the fee, >4km -> ₹35, >8km -> ₹40, floored at ₹22.
--   2. Free delivery is removed. No order is auto-discounted to a ₹0 delivery
--      charge by the "free above ₹X" rule any more, so partners always have a
--      fee to earn from.
--
-- Free delivery came from two places, both handled here:
--   a) promo_delivery_rules rule_type='free_above'  -> deactivated.
--   b) grocery_check_delivery's built-in branch (`subtotal >= free_delivery_threshold`)
--      -> disabled by pushing the threshold out of reach.
--
-- NOTE: customer-issued 'free_delivery' COUPONS (which waive the fee via a
-- delivery_discount) are a deliberate promo and are NOT touched here — they
-- reduce `total`, not `delivery_charge`, so the partner payout is unaffected.
--
-- Idempotent + safe to re-run. Apply:
--   supabase db query --linked -f supabase/migrations/051_delivery_payout_min_and_no_free_delivery.sql
-- ============================================================

-- ---------------------------------------------------------------------------
-- 1. Minimum payout floor setting
-- ---------------------------------------------------------------------------
INSERT INTO public.grocery_config (key, value, description)
SELECT 'payout_min_flat', '22', 'Minimum partner payout (rupees) for any delivered order'
WHERE NOT EXISTS (SELECT 1 FROM public.grocery_config WHERE key = 'payout_min_flat');

-- ---------------------------------------------------------------------------
-- 2. Payout function — apply the ₹22 floor
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.delivery_partner_payout_for(p_order_id bigint)
RETURNS numeric
LANGUAGE plpgsql STABLE AS $$
DECLARE
  v_fee    numeric;
  v_dist   numeric;
  v_share  numeric;
  v_mid_km numeric;
  v_far_km numeric;
  v_mid    numeric;
  v_far    numeric;
  v_min    numeric;
  v_payout numeric;
BEGIN
  SELECT COALESCE(o.delivery_charge, 0) INTO v_fee
  FROM public.grocery_orders o WHERE o.id = p_order_id;
  IF NOT FOUND THEN RETURN 0; END IF;

  v_share  := COALESCE((SELECT value::numeric FROM public.grocery_config WHERE key = 'payout_base_share'), 0.70);
  v_mid_km := COALESCE((SELECT value::numeric FROM public.grocery_config WHERE key = 'payout_mid_km'), 4);
  v_far_km := COALESCE((SELECT value::numeric FROM public.grocery_config WHERE key = 'payout_far_km'), 8);
  v_mid    := COALESCE((SELECT value::numeric FROM public.grocery_config WHERE key = 'payout_mid_flat'), 35);
  v_far    := COALESCE((SELECT value::numeric FROM public.grocery_config WHERE key = 'payout_far_flat'), 40);
  v_min    := COALESCE((SELECT value::numeric FROM public.grocery_config WHERE key = 'payout_min_flat'), 22);

  v_dist := public.delivery_order_distance_km(p_order_id);

  -- Distance tiers take precedence over the percentage share.
  IF v_dist IS NOT NULL AND v_dist > v_far_km THEN
    v_payout := v_far;
  ELSIF v_dist IS NOT NULL AND v_dist > v_mid_km THEN
    v_payout := v_mid;
  ELSE
    v_payout := round(v_fee * v_share);
  END IF;

  -- A delivered order always pays at least the floor.
  RETURN GREATEST(v_payout, v_min);
END $$;

COMMENT ON FUNCTION public.delivery_partner_payout_for(bigint)
  IS 'Partner payout: 70% of the fee within 4km, flat ₹35 beyond 4km, flat ₹40 beyond 8km, minimum ₹22.';

GRANT EXECUTE ON FUNCTION public.delivery_partner_payout_for(bigint) TO authenticated;

-- ---------------------------------------------------------------------------
-- 3. Earnings — surface the floor so the app can show it
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.delivery_earnings()
RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER AS $$
DECLARE
  v_partner public.delivery_partners;
  v_count int := 0;
  v_total numeric := 0;
  v_today_count int := 0;
  v_today numeric := 0;
  v_share numeric;
  v_mid_km numeric;
  v_far_km numeric;
  v_mid numeric;
  v_far numeric;
  v_min numeric;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'LOGIN_REQUIRED'; END IF;
  SELECT * INTO v_partner FROM public.delivery_partners WHERE user_id = auth.uid();
  IF v_partner.id IS NULL THEN RAISE EXCEPTION 'PARTNER_NOT_FOUND'; END IF;

  SELECT count(*)::int,
         COALESCE(sum(COALESCE(dd.partner_payout, public.delivery_partner_payout_for(o.id))), 0)
    INTO v_count, v_total
    FROM public.grocery_orders o
    LEFT JOIN public.grocery_delivery_details dd ON dd.order_id = o.id
   WHERE o.delivery_partner_id = v_partner.id
     AND o.status = 'DELIVERED';

  SELECT count(*)::int,
         COALESCE(sum(COALESCE(dd.partner_payout, public.delivery_partner_payout_for(o.id))), 0)
    INTO v_today_count, v_today
    FROM public.grocery_orders o
    LEFT JOIN public.grocery_delivery_details dd ON dd.order_id = o.id
   WHERE o.delivery_partner_id = v_partner.id
     AND o.status = 'DELIVERED'
     AND COALESCE(dd.delivered_at, o.updated_at) >= date_trunc('day', now());

  v_share  := COALESCE((SELECT value::numeric FROM public.grocery_config WHERE key = 'payout_base_share'), 0.70);
  v_mid_km := COALESCE((SELECT value::numeric FROM public.grocery_config WHERE key = 'payout_mid_km'), 4);
  v_far_km := COALESCE((SELECT value::numeric FROM public.grocery_config WHERE key = 'payout_far_km'), 8);
  v_mid    := COALESCE((SELECT value::numeric FROM public.grocery_config WHERE key = 'payout_mid_flat'), 35);
  v_far    := COALESCE((SELECT value::numeric FROM public.grocery_config WHERE key = 'payout_far_flat'), 40);
  v_min    := COALESCE((SELECT value::numeric FROM public.grocery_config WHERE key = 'payout_min_flat'), 22);

  RETURN jsonb_build_object(
    'delivered_count', v_count,
    'total_earnings', round(v_total, 2),
    'today_count', v_today_count,
    'today_earnings', round(v_today, 2),
    'payout_per_order', CASE WHEN v_count > 0 THEN round(v_total / v_count, 2) ELSE 0 END,
    'base_share', v_share,
    'mid_km', v_mid_km,
    'far_km', v_far_km,
    'mid_flat', v_mid,
    'far_flat', v_far,
    'min_flat', v_min
  );
END $$;

-- ---------------------------------------------------------------------------
-- 4. Remove automatic free delivery
-- ---------------------------------------------------------------------------
-- (a) Deactivate every "free above" delivery rule.
UPDATE public.promo_delivery_rules
   SET is_active = false
 WHERE rule_type = 'free_above' AND is_active;

-- (b) Push the built-in threshold far out of reach so no basket is zeroed.
UPDATE public.grocery_config
   SET value = '999999999',
       description = 'DISABLED — free delivery removed; no basket is auto-zeroed'
 WHERE key = 'free_delivery_threshold';

-- ============================================================
-- VERIFY
--   SELECT key, value FROM public.grocery_config WHERE key LIKE 'payout_%';
--   SELECT id, rule_type, is_active FROM public.promo_delivery_rules;
--   SELECT public.delivery_partner_payout_for(<order_id>);  -- >= 22 always
-- ============================================================
