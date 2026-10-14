-- ============================================================
-- FIXED (TIERED) GROCERY DELIVERY FEE
--
-- Replaces the linear "base + per km" fee with two fixed tiers by
-- distance from the store to the customer's map-picked location:
--
--     distance <= 4 km  ->  ₹40
--     distance  > 4 km  ->  ₹50
--     order >= ₹2000    ->  free (existing free_delivery_threshold)
--
-- The tiers live in `grocery_config` (delivery_tier_km / delivery_tier1_charge
-- / delivery_tier2_charge) so they can be tuned without a code change.
--
-- The authoritative charge is computed by `grocery_check_delivery`, which
-- `promo_compute_delivery` (used by checkout + `grocery_place_order`) falls
-- back to when no promo rule matches. The earlier linear
-- `base_plus_distance` promo rule is deactivated so the tiered base wins.
--
-- Idempotent + safe to re-run. Apply:
--   supabase db query --linked -f supabase/migrations/047_tiered_delivery_fee.sql
-- ============================================================

-- 1. Tier settings (only inserted if absent; edit values in grocery_config).
INSERT INTO public.grocery_config (key, value, description)
SELECT 'delivery_tier_km', '4', 'Distance (km) at or below which the first delivery tier applies'
WHERE NOT EXISTS (SELECT 1 FROM public.grocery_config WHERE key = 'delivery_tier_km');

INSERT INTO public.grocery_config (key, value, description)
SELECT 'delivery_tier1_charge', '40', 'Delivery fee (₹) within delivery_tier_km'
WHERE NOT EXISTS (SELECT 1 FROM public.grocery_config WHERE key = 'delivery_tier1_charge');

INSERT INTO public.grocery_config (key, value, description)
SELECT 'delivery_tier2_charge', '50', 'Delivery fee (₹) beyond delivery_tier_km'
WHERE NOT EXISTS (SELECT 1 FROM public.grocery_config WHERE key = 'delivery_tier2_charge');

-- 2. grocery_check_delivery — same contract, but fixed distance tiers instead
--    of the config normal/far charge.
CREATE OR REPLACE FUNCTION public.grocery_check_delivery(
  p_store_id bigint,
  p_lat double precision,
  p_lng double precision,
  p_subtotal numeric DEFAULT 0
) RETURNS jsonb
LANGUAGE plpgsql STABLE AS $$
DECLARE
  v_store RECORD;
  v_radius numeric;
  v_dist double precision;
  v_zone RECORD;
  v_zone_found boolean := false;
  v_free_threshold numeric;
  v_tier_km numeric;
  v_tier1 numeric;
  v_tier2 numeric;
  v_min_order numeric := 0;
  v_charge numeric;
BEGIN
  v_free_threshold := COALESCE(
    (SELECT value::numeric FROM public.grocery_config WHERE key = 'free_delivery_threshold'), 2000);
  v_tier_km := COALESCE(
    (SELECT value::numeric FROM public.grocery_config WHERE key = 'delivery_tier_km'), 4);
  v_tier1 := COALESCE(
    (SELECT value::numeric FROM public.grocery_config WHERE key = 'delivery_tier1_charge'), 40);
  v_tier2 := COALESCE(
    (SELECT value::numeric FROM public.grocery_config WHERE key = 'delivery_tier2_charge'), 50);

  SELECT * INTO v_store FROM public.grocery_shops WHERE id = p_store_id;
  IF v_store.id IS NULL THEN
    RETURN jsonb_build_object('serviceable', false, 'reason', 'STORE_NOT_FOUND');
  END IF;

  IF v_store.delivery_available IS FALSE THEN
    RETURN jsonb_build_object('serviceable', false, 'reason', 'DELIVERY_UNAVAILABLE');
  END IF;

  -- No store pin or no customer pin: cannot measure distance. Do not block,
  -- but charge the upper tier so we never accidentally deliver free.
  IF v_store.latitude IS NULL OR v_store.longitude IS NULL
     OR p_lat IS NULL OR p_lng IS NULL THEN
    RETURN jsonb_build_object(
      'serviceable', true,
      'reason', 'UNVERIFIED',
      'delivery_charge', v_tier2,
      'free_delivery_threshold', v_free_threshold,
      'min_order_value', COALESCE(v_store.minimum_order_value, 0)
    );
  END IF;

  v_dist := public.geo_distance_km(v_store.latitude, v_store.longitude, p_lat, p_lng);
  v_radius := COALESCE(NULLIF(v_store.service_radius_km, 0),
                       COALESCE((SELECT value::numeric FROM public.grocery_config WHERE key = 'service_radius_km'), 5));

  -- Find an active zone covering the point (radius zones first, then polygons).
  FOR v_zone IN
    SELECT * FROM public.grocery_delivery_zones
    WHERE store_id = p_store_id AND is_active
    ORDER BY (zone_type = 'radius') DESC, id ASC
  LOOP
    IF v_zone.zone_type = 'radius'
       AND v_zone.center_lat IS NOT NULL AND v_zone.center_lng IS NOT NULL
       AND v_zone.radius_km IS NOT NULL
       AND public.geo_distance_km(v_zone.center_lat, v_zone.center_lng, p_lat, p_lng) <= v_zone.radius_km THEN
      v_zone_found := true;
      EXIT;
    ELSIF v_zone.zone_type = 'polygon'
       AND public.geo_point_in_polygon(p_lat, p_lng, v_zone.polygon) THEN
      v_zone_found := true;
      EXIT;
    END IF;
  END LOOP;

  IF NOT v_zone_found AND v_dist > v_radius THEN
    RETURN jsonb_build_object(
      'serviceable', false,
      'reason', 'OUTSIDE_SERVICE_AREA',
      'distance_km', round(v_dist::numeric, 1),
      'radius_km', v_radius
    );
  END IF;

  IF v_zone_found THEN
    v_radius := COALESCE(v_zone.radius_km, v_radius);
    v_min_order := COALESCE(v_zone.min_order_value, COALESCE(v_store.minimum_order_value, 0));
  ELSE
    v_min_order := COALESCE(v_store.minimum_order_value, 0);
  END IF;

  -- Fixed distance tiers. Orders at/above the free threshold deliver free.
  IF p_subtotal >= v_free_threshold THEN
    v_charge := 0;
  ELSIF v_dist <= v_tier_km THEN
    v_charge := v_tier1;
  ELSE
    v_charge := v_tier2;
  END IF;

  RETURN jsonb_build_object(
    'serviceable', true,
    'reason', 'OK',
    'distance_km', round(v_dist::numeric, 1),
    'radius_km', v_radius,
    'delivery_charge', v_charge,
    'free_delivery_threshold', v_free_threshold,
    'min_order_value', v_min_order
  );
END $$;

-- 3. Deactivate the earlier linear distance rule so the tiered base applies.
--    (Re-enable it in Admin -> Promotions -> Delivery Rules to go back to
--    per-km pricing.)
UPDATE public.promo_delivery_rules
SET is_active = false, updated_at = now()
WHERE rule_scope = 'global'
  AND rule_type  = 'base_plus_distance'
  AND name       = 'Distance-based delivery';
