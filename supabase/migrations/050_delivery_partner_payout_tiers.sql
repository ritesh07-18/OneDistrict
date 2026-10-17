-- ============================================================
-- DELIVERY PARTNER PAYOUT — distance-tiered commission
--
-- Replaces the old flat ₹30 `delivery_payout` with a per-order, distance
-- based payout so a partner is paid fairly for longer runs:
--
--   store -> customer distance  <= 4 km   ->  70% of the delivery fee (₹28 on a ₹40 fee)
--   store -> customer distance  >  4 km   ->  flat ₹35
--   store -> customer distance  >  8 km   ->  flat ₹40
--
-- The distance is the store->customer drop distance (geo_distance_km between
-- the shop pin and the order's delivery pin), NOT the partner's pickup leg.
-- The delivery fee is `grocery_orders.delivery_charge`.
--
-- Everything is tunable from `grocery_config` (no code change needed):
--   payout_base_share = 0.70   partner share of the fee for near orders
--   payout_mid_km     = 4      flat ₹35 applies when distance > this
--   payout_far_km     = 8      flat ₹40 applies when distance > this
--   payout_mid_flat   = 35
--   payout_far_flat   = 40
--
-- The computed payout is SNAPSHOTTED onto `grocery_delivery_details`
-- (partner_payout + payout_distance_km) when the partner dispatches / completes,
-- so historical earnings never change if the config is edited later.
-- `delivery_earnings()` sums the snapshot and falls back to recomputing for
-- legacy rows that pre-date this migration.
--
-- Also exposes the payout on `delivery_my_jobs` so the app can show per-job pay.
--
-- Idempotent + safe to re-run. Apply:
--   supabase db query --linked -f supabase/migrations/050_delivery_partner_payout_tiers.sql
-- ============================================================

-- ---------------------------------------------------------------------------
-- 1. Payout settings (only inserted if absent; tune the values in grocery_config)
-- ---------------------------------------------------------------------------
INSERT INTO public.grocery_config (key, value, description)
SELECT 'payout_base_share', '0.70', 'Partner share of the delivery fee for orders within payout_mid_km'
WHERE NOT EXISTS (SELECT 1 FROM public.grocery_config WHERE key = 'payout_base_share');

INSERT INTO public.grocery_config (key, value, description)
SELECT 'payout_mid_km', '4', 'Flat mid-tier payout applies when the store->customer distance is MORE than this (km)'
WHERE NOT EXISTS (SELECT 1 FROM public.grocery_config WHERE key = 'payout_mid_km');

INSERT INTO public.grocery_config (key, value, description)
SELECT 'payout_far_km', '8', 'Flat far-tier payout applies when the store->customer distance is MORE than this (km)'
WHERE NOT EXISTS (SELECT 1 FROM public.grocery_config WHERE key = 'payout_far_km');

INSERT INTO public.grocery_config (key, value, description)
SELECT 'payout_mid_flat', '35', 'Flat partner payout (rupees) for orders beyond payout_mid_km'
WHERE NOT EXISTS (SELECT 1 FROM public.grocery_config WHERE key = 'payout_mid_flat');

INSERT INTO public.grocery_config (key, value, description)
SELECT 'payout_far_flat', '40', 'Flat partner payout (rupees) for orders beyond payout_far_km'
WHERE NOT EXISTS (SELECT 1 FROM public.grocery_config WHERE key = 'payout_far_flat');

-- ---------------------------------------------------------------------------
-- 2. Snapshot columns on grocery_delivery_details
-- ---------------------------------------------------------------------------
ALTER TABLE public.grocery_delivery_details
  ADD COLUMN IF NOT EXISTS partner_payout numeric,
  ADD COLUMN IF NOT EXISTS payout_distance_km numeric;

-- ---------------------------------------------------------------------------
-- 3. Helpers
-- ---------------------------------------------------------------------------

-- Store -> customer drop distance (km) for an order; NULL when a pin is missing.
CREATE OR REPLACE FUNCTION public.delivery_order_distance_km(p_order_id bigint)
RETURNS numeric
LANGUAGE sql STABLE AS $$
  SELECT public.geo_distance_km(s.latitude, s.longitude, o.delivery_lat, o.delivery_lng)
  FROM public.grocery_orders o
  JOIN public.grocery_shops s ON s.id = o.store_id
  WHERE o.id = p_order_id
    AND s.latitude IS NOT NULL AND s.longitude IS NOT NULL
    AND o.delivery_lat IS NOT NULL AND o.delivery_lng IS NOT NULL;
$$;

COMMENT ON FUNCTION public.delivery_order_distance_km(bigint)
  IS 'Store->customer distance (km) used to pick the partner payout tier.';

-- The partner payout for an order, per the distance tiers at the top of this file.
CREATE OR REPLACE FUNCTION public.delivery_partner_payout_for(p_order_id bigint)
RETURNS numeric
LANGUAGE plpgsql STABLE AS $$
DECLARE
  v_fee     numeric;
  v_dist    numeric;
  v_share   numeric;
  v_mid_km  numeric;
  v_far_km  numeric;
  v_mid     numeric;
  v_far     numeric;
BEGIN
  SELECT COALESCE(o.delivery_charge, 0) INTO v_fee
  FROM public.grocery_orders o WHERE o.id = p_order_id;
  IF NOT FOUND THEN RETURN 0; END IF;

  v_share  := COALESCE((SELECT value::numeric FROM public.grocery_config WHERE key = 'payout_base_share'), 0.70);
  v_mid_km := COALESCE((SELECT value::numeric FROM public.grocery_config WHERE key = 'payout_mid_km'), 4);
  v_far_km := COALESCE((SELECT value::numeric FROM public.grocery_config WHERE key = 'payout_far_km'), 8);
  v_mid    := COALESCE((SELECT value::numeric FROM public.grocery_config WHERE key = 'payout_mid_flat'), 35);
  v_far    := COALESCE((SELECT value::numeric FROM public.grocery_config WHERE key = 'payout_far_flat'), 40);

  v_dist := public.delivery_order_distance_km(p_order_id);

  -- Distance tiers take precedence over the percentage share.
  IF v_dist IS NOT NULL AND v_dist > v_far_km THEN
    RETURN v_far;
  ELSIF v_dist IS NOT NULL AND v_dist > v_mid_km THEN
    RETURN v_mid;
  END IF;

  -- Near orders (or unknown distance): partner earns the configured share of the fee.
  RETURN round(v_fee * v_share);
END $$;

COMMENT ON FUNCTION public.delivery_partner_payout_for(bigint)
  IS 'Partner payout for an order: 70% of the fee within 4km, flat ₹35 beyond 4km, flat ₹40 beyond 8km.';

GRANT EXECUTE ON FUNCTION public.delivery_order_distance_km(bigint) TO authenticated;
GRANT EXECUTE ON FUNCTION public.delivery_partner_payout_for(bigint) TO authenticated;

-- ---------------------------------------------------------------------------
-- 4. Snapshot the payout when a partner dispatches / completes
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.delivery_start(p_order_id bigint)
RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER AS $$
DECLARE
  v_order public.grocery_orders;
  v_partner public.delivery_partners;
  v_store public.grocery_shops;
  v_payout numeric;
  v_dist numeric;
BEGIN
  v_order := public.delivery_assert_assigned(p_order_id);
  IF v_order.status <> 'PACKED' THEN RAISE EXCEPTION 'INVALID_STATE'; END IF;
  SELECT * INTO v_partner FROM public.delivery_partners WHERE id = v_order.delivery_partner_id;
  SELECT * INTO v_store FROM public.grocery_shops WHERE id = v_order.store_id;

  v_payout := public.delivery_partner_payout_for(p_order_id);
  v_dist   := public.delivery_order_distance_km(p_order_id);

  INSERT INTO public.grocery_delivery_details
    (order_id, delivery_person_name, delivery_person_phone, dispatched_at, partner_payout, payout_distance_km)
  VALUES (p_order_id, v_partner.full_name, v_partner.phone, now(), v_payout, v_dist)
  ON CONFLICT (order_id) DO UPDATE SET
    delivery_person_name = EXCLUDED.delivery_person_name,
    delivery_person_phone = EXCLUDED.delivery_person_phone,
    dispatched_at = now(), failed_at = NULL, failure_reason = '', delivered_at = NULL,
    partner_payout = EXCLUDED.partner_payout,
    payout_distance_km = EXCLUDED.payout_distance_km;

  UPDATE public.grocery_orders SET status = 'OUT_FOR_DELIVERY', updated_at = now()
    WHERE id = p_order_id;

  PERFORM public.grocery_record_history(p_order_id, 'PACKED', 'OUT_FOR_DELIVERY', 'delivery',
    'Picked up for delivery by ' || v_partner.full_name, auth.uid());

  PERFORM public.grocery_notify('ORDER_OUT_FOR_DELIVERY', v_order.customer_id, p_order_id,
    'Out for delivery', 'Your order is out for delivery.');
  PERFORM public.grocery_notify('ORDER_OUT_FOR_DELIVERY', v_store.store_owner_id, p_order_id,
    'Out for delivery', 'Order ' || COALESCE(v_order.order_no, '') || ' is out for delivery.');

  RETURN jsonb_build_object('order_id', p_order_id, 'status', 'OUT_FOR_DELIVERY',
    'partner_payout', v_payout, 'distance_km', v_dist);
END $$;

CREATE OR REPLACE FUNCTION public.delivery_complete(p_order_id bigint, p_note text DEFAULT '')
RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER AS $$
DECLARE
  v_order public.grocery_orders;
  v_store public.grocery_shops;
  v_payout numeric;
  v_dist numeric;
BEGIN
  v_order := public.delivery_assert_assigned(p_order_id);
  IF v_order.status NOT IN ('OUT_FOR_DELIVERY', 'PACKED') THEN RAISE EXCEPTION 'INVALID_STATE'; END IF;
  SELECT * INTO v_store FROM public.grocery_shops WHERE id = v_order.store_id;

  v_payout := public.delivery_partner_payout_for(p_order_id);
  v_dist   := public.delivery_order_distance_km(p_order_id);

  INSERT INTO public.grocery_delivery_details (order_id, delivered_at, partner_payout, payout_distance_km)
  VALUES (p_order_id, now(), v_payout, v_dist)
  ON CONFLICT (order_id) DO UPDATE SET
    delivered_at = now(), failed_at = NULL, failure_reason = '',
    partner_payout = EXCLUDED.partner_payout,
    payout_distance_km = EXCLUDED.payout_distance_km;

  UPDATE public.grocery_orders SET status = 'DELIVERED', updated_at = now()
    WHERE id = p_order_id;

  UPDATE public.delivery_partners SET availability = 'online', updated_at = now()
    WHERE id = v_order.delivery_partner_id;

  PERFORM public.grocery_record_history(p_order_id, v_order.status, 'DELIVERED', 'delivery',
    CASE WHEN COALESCE(p_note, '') = '' THEN 'Delivered by partner' ELSE p_note END, auth.uid());

  PERFORM public.grocery_notify('ORDER_DELIVERED', v_order.customer_id, p_order_id,
    'Delivered', 'Your order has been delivered.');
  PERFORM public.grocery_notify('ORDER_DELIVERED', v_store.store_owner_id, p_order_id,
    'Delivered', 'Order ' || COALESCE(v_order.order_no, '') || ' was delivered.');

  RETURN jsonb_build_object('order_id', p_order_id, 'status', 'DELIVERED',
    'partner_payout', v_payout, 'distance_km', v_dist);
END $$;

-- ---------------------------------------------------------------------------
-- 5. Earnings — sum the per-order payout (recompute legacy rows on the fly)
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
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'LOGIN_REQUIRED'; END IF;
  SELECT * INTO v_partner FROM public.delivery_partners WHERE user_id = auth.uid();
  IF v_partner.id IS NULL THEN RAISE EXCEPTION 'PARTNER_NOT_FOUND'; END IF;

  -- Lifetime.
  SELECT count(*)::int,
         COALESCE(sum(COALESCE(dd.partner_payout, public.delivery_partner_payout_for(o.id))), 0)
    INTO v_count, v_total
    FROM public.grocery_orders o
    LEFT JOIN public.grocery_delivery_details dd ON dd.order_id = o.id
   WHERE o.delivery_partner_id = v_partner.id
     AND o.status = 'DELIVERED';

  -- Today.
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

  RETURN jsonb_build_object(
    'delivered_count', v_count,
    'total_earnings', round(v_total, 2),
    'today_count', v_today_count,
    'today_earnings', round(v_today, 2),
    -- average per delivered order (kept for backward compatibility)
    'payout_per_order', CASE WHEN v_count > 0 THEN round(v_total / v_count, 2) ELSE 0 END,
    -- payout tier config so the app can render the breakdown
    'base_share', v_share,
    'mid_km', v_mid_km,
    'far_km', v_far_km,
    'mid_flat', v_mid,
    'far_flat', v_far
  );
END $$;

-- ---------------------------------------------------------------------------
-- 6. Expose the payout on the partner's job list
--    (DROP first: adding OUT columns changes the return row type.)
-- ---------------------------------------------------------------------------
DROP FUNCTION IF EXISTS public.delivery_my_jobs(text);

CREATE OR REPLACE FUNCTION public.delivery_my_jobs(p_state text DEFAULT 'active')
RETURNS TABLE (
  order_id bigint,
  order_no text,
  status text,
  store_id bigint,
  store_name text,
  store_lat double precision,
  store_lng double precision,
  delivery_address text,
  delivery_landmark text,
  delivery_lat double precision,
  delivery_lng double precision,
  customer_name text,
  customer_phone text,
  total numeric,
  item_count int,
  delivered_at timestamptz,
  created_at timestamptz,
  partner_payout numeric,
  payout_distance_km numeric
)
LANGUAGE plpgsql SECURITY DEFINER AS $$
DECLARE
  v_partner public.delivery_partners;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'LOGIN_REQUIRED'; END IF;
  SELECT * INTO v_partner FROM public.delivery_partners WHERE user_id = auth.uid();
  IF v_partner.id IS NULL THEN RAISE EXCEPTION 'PARTNER_NOT_FOUND'; END IF;

  RETURN QUERY
  SELECT
    o.id, o.order_no, o.status, o.store_id, s.name,
    s.latitude, s.longitude,
    o.delivery_address, o.delivery_landmark, o.delivery_lat, o.delivery_lng,
    o.customer_name, o.customer_phone, o.total,
    (SELECT count(*)::int FROM public.grocery_order_items i WHERE i.order_id = o.id),
    dd.delivered_at,
    o.created_at,
    -- For active jobs the payout is not final; recompute it so the partner can
    -- preview the pay. For delivered jobs use the immutable snapshot.
    CASE WHEN o.status IN ('DELIVERED', 'DELIVERY_FAILED')
         THEN COALESCE(dd.partner_payout, public.delivery_partner_payout_for(o.id))
         ELSE public.delivery_partner_payout_for(o.id) END,
    COALESCE(dd.payout_distance_km, public.delivery_order_distance_km(o.id))
  FROM public.grocery_orders o
  JOIN public.grocery_shops s ON s.id = o.store_id
  LEFT JOIN public.grocery_delivery_details dd ON dd.order_id = o.id
  WHERE o.delivery_partner_id = v_partner.id
    AND CASE
      WHEN p_state = 'history' THEN o.status IN ('DELIVERED', 'DELIVERY_FAILED')
      WHEN p_state = 'active'  THEN o.status IN ('PACKED', 'OUT_FOR_DELIVERY')
      ELSE TRUE
    END
  ORDER BY o.created_at DESC
  LIMIT 100;
END $$;

-- ============================================================
-- VERIFY
--   SELECT key, value FROM public.grocery_config WHERE key LIKE 'payout_%';
--   SELECT public.delivery_partner_payout_for(<order_id>);  -- 28 / 35 / 40 by tier
-- ============================================================

-- ---------------------------------------------------------------------------
-- 7. Show the payout estimate on the available pool
--    (DROP first: adding OUT columns changes the return row type.)
-- ---------------------------------------------------------------------------
DROP FUNCTION IF EXISTS public.delivery_available_orders();

CREATE OR REPLACE FUNCTION public.delivery_available_orders()
RETURNS TABLE (
  order_id bigint,
  order_no text,
  store_id bigint,
  store_name text,
  store_lat double precision,
  store_lng double precision,
  delivery_address text,
  delivery_landmark text,
  delivery_lat double precision,
  delivery_lng double precision,
  distance_km double precision,
  total numeric,
  item_count int,
  created_at timestamptz,
  partner_payout numeric
)
LANGUAGE plpgsql SECURITY DEFINER AS $$
DECLARE
  v_partner public.delivery_partners;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'LOGIN_REQUIRED'; END IF;
  SELECT * INTO v_partner FROM public.delivery_partners WHERE user_id = auth.uid();
  IF v_partner.id IS NULL THEN RAISE EXCEPTION 'PARTNER_NOT_FOUND'; END IF;

  RETURN QUERY
  SELECT
    o.id, o.order_no, o.store_id, s.name,
    s.latitude, s.longitude,
    o.delivery_address, o.delivery_landmark, o.delivery_lat, o.delivery_lng,
    CASE
      WHEN v_partner.current_lat IS NULL OR s.latitude IS NULL THEN NULL
      ELSE round(public.geo_distance_km(v_partner.current_lat, v_partner.current_lng, s.latitude, s.longitude)::numeric, 1)::double precision
    END AS distance_km,
    o.total,
    (SELECT count(*)::int FROM public.grocery_order_items i WHERE i.order_id = o.id),
    o.created_at,
    public.delivery_partner_payout_for(o.id)
  FROM public.grocery_orders o
  JOIN public.grocery_shops s ON s.id = o.store_id
  WHERE o.status = 'PACKED'
    AND o.delivery_partner_id IS NULL
    AND s.delivery_available IS NOT FALSE
    AND (
      v_partner.current_lat IS NULL OR s.latitude IS NULL OR s.longitude IS NULL
      OR public.geo_distance_km(v_partner.current_lat, v_partner.current_lng, s.latitude, s.longitude)
         <= COALESCE(NULLIF(s.service_radius_km, 0),
                     COALESCE((SELECT value::numeric FROM public.grocery_config WHERE key = 'service_radius_km'), 5))
    )
  ORDER BY o.created_at ASC
  LIMIT 50;
END $$;
