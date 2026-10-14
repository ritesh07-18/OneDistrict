-- ============================================================
-- BULK-ORDER DELIVERY FEE
--
-- Adds a flat "big basket" delivery fee on top of the tiered distance fee:
--
--   more than 4 products in the order AND order amount > ₹2000
--       ->  ₹70, regardless of distance
--
-- Precedence (highest first):
--   1. bulk basket  -> ₹70  (item count > bulk_min_items AND subtotal > bulk_min_amount)
--   2. free above   -> ₹0   (subtotal >= free_delivery_threshold)
--   3. distance tier-> ₹40 within delivery_tier_km, else ₹50
--
-- The item count is the number of DISTINCT products (order lines). Thresholds
-- live in `grocery_config` so they can be tuned without a code change:
--   bulk_min_items      = 4      (charge when the order has MORE than this)
--   bulk_min_amount     = 2000   (and the amount is MORE than this)
--   bulk_delivery_charge= 70
--
-- `grocery_check_delivery` now accepts `p_item_count`. `promo_compute_delivery`
-- forwards it and, when the bulk rule fires, skips the promo_delivery_rules
-- loop so the active `free_above` rule cannot zero the bulk charge.
-- `grocery_place_order` / `grocery_validate_coupon` pass the real line count.
--
-- The 4-arg overloads of the two delivery functions are dropped so a 4-arg
-- call still resolves (to the new defaulted 5-arg signature) with no ambiguity.
--
-- Idempotent + safe to re-run. Apply:
--   supabase db query --linked -f supabase/migrations/048_bulk_delivery_fee.sql
-- ============================================================

-- 1. Bulk settings (only inserted if absent; edit values in grocery_config).
INSERT INTO public.grocery_config (key, value, description)
SELECT 'bulk_min_items', '4', 'Charge the flat bulk fee when the order has MORE than this many distinct products'
WHERE NOT EXISTS (SELECT 1 FROM public.grocery_config WHERE key = 'bulk_min_items');

INSERT INTO public.grocery_config (key, value, description)
SELECT 'bulk_min_amount', '2000', 'Charge the flat bulk fee when the order amount is MORE than this'
WHERE NOT EXISTS (SELECT 1 FROM public.grocery_config WHERE key = 'bulk_min_amount');

INSERT INTO public.grocery_config (key, value, description)
SELECT 'bulk_delivery_charge', '70', 'Flat delivery fee for a bulk basket, irrespective of distance'
WHERE NOT EXISTS (SELECT 1 FROM public.grocery_config WHERE key = 'bulk_delivery_charge');

-- 2. grocery_check_delivery — adds the bulk basket rule ahead of the tiers.
DROP FUNCTION IF EXISTS public.grocery_check_delivery(bigint, double precision, double precision, numeric);

CREATE OR REPLACE FUNCTION public.grocery_check_delivery(
  p_store_id bigint,
  p_lat double precision,
  p_lng double precision,
  p_subtotal numeric DEFAULT 0,
  p_item_count int DEFAULT 0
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
  v_bulk_min_items int;
  v_bulk_min_amount numeric;
  v_bulk_charge numeric;
  v_bulk boolean;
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
  v_bulk_min_items := COALESCE(
    (SELECT value::int FROM public.grocery_config WHERE key = 'bulk_min_items'), 4);
  v_bulk_min_amount := COALESCE(
    (SELECT value::numeric FROM public.grocery_config WHERE key = 'bulk_min_amount'), 2000);
  v_bulk_charge := COALESCE(
    (SELECT value::numeric FROM public.grocery_config WHERE key = 'bulk_delivery_charge'), 70);

  -- A big basket pays the flat bulk fee no matter how far it is going.
  v_bulk := (COALESCE(p_item_count, 0) > v_bulk_min_items)
            AND (COALESCE(p_subtotal, 0) > v_bulk_min_amount);

  SELECT * INTO v_store FROM public.grocery_shops WHERE id = p_store_id;
  IF v_store.id IS NULL THEN
    RETURN jsonb_build_object('serviceable', false, 'reason', 'STORE_NOT_FOUND');
  END IF;

  IF v_store.delivery_available IS FALSE THEN
    RETURN jsonb_build_object('serviceable', false, 'reason', 'DELIVERY_UNAVAILABLE');
  END IF;

  -- No store pin or no customer pin: cannot measure distance. Do not block,
  -- but charge the upper tier (or the bulk fee) so we never deliver free.
  IF v_store.latitude IS NULL OR v_store.longitude IS NULL
     OR p_lat IS NULL OR p_lng IS NULL THEN
    RETURN jsonb_build_object(
      'serviceable', true,
      'reason', 'UNVERIFIED',
      'delivery_charge', CASE WHEN v_bulk THEN v_bulk_charge ELSE v_tier2 END,
      'bulk', v_bulk,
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

  -- Bulk basket first (irrespective of distance), then free-above, then tiers.
  IF v_bulk THEN
    v_charge := v_bulk_charge;
  ELSIF p_subtotal >= v_free_threshold THEN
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
    'bulk', v_bulk,
    'free_delivery_threshold', v_free_threshold,
    'min_order_value', v_min_order
  );
END $$;

COMMENT ON FUNCTION public.grocery_check_delivery(bigint, double precision, double precision, numeric, integer)
  IS 'Authoritative grocery delivery check: bulk basket fee, free-above threshold, then fixed distance tiers.';

GRANT EXECUTE ON FUNCTION public.grocery_check_delivery(bigint, double precision, double precision, numeric, integer) TO anon, authenticated;

-- 3. promo_compute_delivery — forwards the item count and skips promo rules
--    for a bulk basket so the free_above rule cannot zero the flat bulk fee.
DROP FUNCTION IF EXISTS public.promo_compute_delivery(bigint, double precision, double precision, numeric);

CREATE OR REPLACE FUNCTION public.promo_compute_delivery(
  p_store_id bigint,
  p_lat double precision,
  p_lng double precision,
  p_subtotal numeric,
  p_item_count int DEFAULT 0
) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = ''
AS $fn$
DECLARE
  v_check jsonb;
  v_serviceable boolean;
  v_charge numeric;
  v_base numeric;
  v_distance numeric;
  v_bulk boolean;
  v_rule RECORD;
  v_rule_charge numeric;
  v_express numeric := 0;
  v_peak numeric := 0;
BEGIN
  v_check := public.grocery_check_delivery(p_store_id, p_lat, p_lng, COALESCE(p_subtotal, 0), COALESCE(p_item_count, 0));
  v_serviceable := COALESCE((v_check->>'serviceable')::boolean, true);
  v_base := COALESCE((v_check->>'delivery_charge')::numeric, 0);
  v_charge := v_base;
  v_distance := COALESCE((v_check->>'distance_km')::numeric, 0);
  v_bulk := COALESCE((v_check->>'bulk')::boolean, false);

  -- A bulk basket is priced by the flat bulk fee; promo delivery rules
  -- (e.g. free-above) do not apply.
  IF NOT v_bulk THEN
    -- Most specific rule wins: zone first, then store, then global.
    FOR v_rule IN
      SELECT * FROM public.promo_delivery_rules r
      WHERE r.is_active
        AND (r.starts_at IS NULL OR r.starts_at <= now())
        AND (r.ends_at   IS NULL OR r.ends_at   >  now())
        AND (
          (r.rule_scope = 'zone'   AND r.zone_id  IS NOT NULL AND EXISTS (
              SELECT 1 FROM public.grocery_delivery_zones z
              WHERE z.id = r.zone_id AND z.store_id = p_store_id
                AND (
                  (z.zone_type = 'radius' AND z.center_lat IS NOT NULL AND z.center_lng IS NOT NULL
                     AND z.radius_km IS NOT NULL AND p_lat IS NOT NULL AND p_lng IS NOT NULL
                     AND public.geo_distance_km(z.center_lat, z.center_lng, p_lat, p_lng) <= z.radius_km)
                  OR (z.zone_type = 'polygon' AND public.geo_point_in_polygon(p_lat, p_lng, z.polygon))
                )
            ))
          OR (r.rule_scope = 'store'  AND r.store_id = p_store_id)
          OR (r.rule_scope = 'global')
        )
      ORDER BY
        CASE r.rule_scope WHEN 'zone' THEN 0 WHEN 'store' THEN 1 ELSE 2 END,
        r.priority ASC, r.id ASC
    LOOP
      IF v_rule.rule_type = 'surcharge' THEN
        v_express := v_express + COALESCE(v_rule.express_surcharge, 0);
        v_peak := v_peak + COALESCE(v_rule.peak_surcharge, 0);
        CONTINUE;
      END IF;

      v_rule_charge := NULL;
      IF v_rule.rule_type = 'free_above' THEN
        IF v_rule.free_above IS NOT NULL AND COALESCE(p_subtotal, 0) >= v_rule.free_above THEN
          v_rule_charge := 0;
        END IF;
      ELSIF v_rule.rule_type = 'flat' THEN
        v_rule_charge := COALESCE(v_rule.base_fee, v_charge);
      ELSIF v_rule.rule_type = 'base_plus_distance' THEN
        v_rule_charge := COALESCE(v_rule.base_fee, 0) + COALESCE(v_rule.per_km, 0) * v_distance;
      END IF;

      IF v_rule_charge IS NOT NULL THEN
        v_rule_charge := v_rule_charge + v_express + v_peak;
        v_rule_charge := GREATEST(v_rule_charge, COALESCE(v_rule.min_fee, 0));
        IF v_rule.max_fee IS NOT NULL THEN
          v_rule_charge := LEAST(v_rule_charge, v_rule.max_fee);
        END IF;
        v_charge := round(v_rule_charge, 2);
        EXIT;
      END IF;
    END LOOP;
  END IF;

  RETURN jsonb_build_object(
    'serviceable', v_serviceable,
    'reason', COALESCE(v_check->>'reason', 'OK'),
    'distance_km', v_distance,
    'radius_km', COALESCE((v_check->>'radius_km')::numeric, 0),
    'base_charge', round(COALESCE(v_base, 0), 2),
    'delivery_charge', round(COALESCE(v_charge, 0), 2),
    'bulk', v_bulk,
    'min_order_value', COALESCE((v_check->>'min_order_value')::numeric, 0),
    'free_delivery_threshold', COALESCE((v_check->>'free_delivery_threshold')::numeric, 0)
  );
END $fn$;

COMMENT ON FUNCTION public.promo_compute_delivery(bigint, double precision, double precision, numeric, integer)
  IS 'Authoritative grocery delivery fee. Bulk baskets use a flat fee; otherwise promo_delivery_rules layer on the store/zone/config base.';

GRANT EXECUTE ON FUNCTION public.promo_compute_delivery(bigint, double precision, double precision, numeric, integer) TO anon, authenticated;

-- 4. grocery_validate_coupon — pass the live line count so previews match.
CREATE OR REPLACE FUNCTION public.grocery_validate_coupon(
  p_store_id bigint,
  p_lat double precision,
  p_lng double precision,
  p_items jsonb,
  p_coupon_code text
) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $fn$
DECLARE
  v_items jsonb := '[]'::jsonb;
  v_item jsonb;
  v_prod RECORD;
  v_qty int;
  v_subtotal numeric := 0;
  v_delivery jsonb;
  v_code text := public.promo_normalize_code(p_coupon_code);
  v_coupon RECORD;
  v_result jsonb;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'LOGIN_REQUIRED'; END IF;
  IF v_code = '' THEN
    RETURN jsonb_build_object('valid', false, 'reason', 'COUPON_NOT_FOUND');
  END IF;

  -- Rebuild trusted line data from live product prices.
  FOR v_item IN SELECT * FROM jsonb_array_elements(COALESCE(p_items, '[]'::jsonb)) LOOP
    v_qty := COALESCE((v_item->>'qty')::int, 0);
    IF v_qty < 1 THEN CONTINUE; END IF;
    SELECT id, price, is_available, is_hidden, brand, category_id
      INTO v_prod FROM public.grocery_products
      WHERE id = (v_item->>'product_id')::bigint AND shop_id = p_store_id;
    IF v_prod.id IS NULL OR v_prod.is_available IS NOT TRUE OR v_prod.is_hidden IS TRUE THEN
      CONTINUE;
    END IF;
    v_items := v_items || jsonb_build_object(
      'product_id', v_prod.id, 'category_id', v_prod.category_id, 'brand', v_prod.brand,
      'qty', v_qty, 'line_total', round(v_prod.price * v_qty, 2));
    v_subtotal := v_subtotal + round(v_prod.price * v_qty, 2);
  END LOOP;

  v_delivery := public.promo_compute_delivery(
    p_store_id, p_lat, p_lng, v_subtotal, jsonb_array_length(v_items));

  SELECT * INTO v_coupon FROM public.promo_coupons WHERE code = v_code;
  IF v_coupon.id IS NULL THEN
    RETURN jsonb_build_object('valid', false, 'reason', 'COUPON_NOT_FOUND', 'subtotal', v_subtotal);
  END IF;

  v_result := public.promo_evaluate_coupon(
    v_coupon.id, auth.uid(), p_store_id, v_subtotal, v_items,
    COALESCE((v_delivery->>'delivery_charge')::numeric, 0), false);

  RETURN v_result || jsonb_build_object(
    'subtotal', round(v_subtotal, 2),
    'delivery_charge', COALESCE((v_delivery->>'delivery_charge')::numeric, 0),
    'min_order_value', COALESCE((v_delivery->>'min_order_value')::numeric, 0)
  );
END $fn$;

GRANT EXECUTE ON FUNCTION public.grocery_validate_coupon(bigint, double precision, double precision, jsonb, text) TO authenticated;

-- 5. grocery_place_order — identical to the 044 version, but counts the order
--    lines and passes that to promo_compute_delivery for the bulk fee.
CREATE OR REPLACE FUNCTION public.grocery_place_order(
  p_store_id BIGINT,
  p_order_type TEXT,
  p_customer_name TEXT,
  p_customer_phone TEXT,
  p_address TEXT,
  p_landmark TEXT,
  p_lat DOUBLE PRECISION,
  p_lng DOUBLE PRECISION,
  p_instructions TEXT,
  p_payment_method TEXT,
  p_items JSONB,
  p_coupon_code TEXT DEFAULT NULL
) RETURNS JSONB
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $fn$
DECLARE
  v_customer UUID := auth.uid();
  v_store RECORD;
  v_order_id BIGINT;
  v_is_online BOOLEAN;
  v_initial_status TEXT;
  v_subtotal NUMERIC := 0;
  v_product_discount NUMERIC := 0;
  v_delivery_discount NUMERIC := 0;
  v_discount_total NUMERIC := 0;
  v_delivery NUMERIC := 0;
  v_min_order NUMERIC;
  v_total NUMERIC;
  v_check JSONB;
  v_eval JSONB;
  v_eval_items JSONB := '[]'::jsonb;
  v_item_count INT := 0;
  v_product RECORD;
  v_coupon RECORD;
  v_coupon_code TEXT := public.promo_normalize_code(p_coupon_code);
  v_item RECORD;
  v_qty INT;
BEGIN
  IF v_customer IS NULL THEN RAISE EXCEPTION 'LOGIN_REQUIRED'; END IF;
  IF p_store_id IS NULL OR p_items IS NULL OR jsonb_array_length(p_items) = 0 THEN
    RAISE EXCEPTION 'INVALID_ORDER';
  END IF;

  SELECT * INTO v_store FROM public.grocery_shops WHERE id = p_store_id;
  IF v_store IS NULL THEN RAISE EXCEPTION 'STORE_NOT_FOUND'; END IF;
  IF v_store.operating_status IN ('closed', 'temporarily_unavailable') THEN
    RAISE EXCEPTION 'STORE_CLOSED';
  END IF;
  IF v_store.delivery_available IS FALSE THEN
    RAISE EXCEPTION 'DELIVERY_UNAVAILABLE';
  END IF;

  v_is_online := COALESCE(p_payment_method, 'cod') = 'online';
  v_initial_status := CASE WHEN v_is_online THEN 'AWAITING_PAYMENT' ELSE 'PENDING_STORE_APPROVAL' END;

  BEGIN
    INSERT INTO public.grocery_orders (
      customer_id, store_id, order_type, customer_name, customer_phone,
      delivery_address, delivery_landmark, delivery_lat, delivery_lng, delivery_instructions,
      payment_method, payment_status, status, delivery_charge
    ) VALUES (
      v_customer, p_store_id, COALESCE(p_order_type, 'normal'),
      COALESCE(NULLIF(p_customer_name, ''), 'Customer'),
      COALESCE(p_customer_phone, ''),
      COALESCE(p_address, ''), COALESCE(p_landmark, ''), p_lat, p_lng, COALESCE(p_instructions, ''),
      COALESCE(p_payment_method, 'cod'), 'pending', v_initial_status, 0
    ) RETURNING id INTO v_order_id;
  EXCEPTION WHEN OTHERS THEN
    RAISE EXCEPTION 'ORDER_CREATE_FAILED';
  END;

  FOR v_item IN
    SELECT (elem->>'product_id')::BIGINT AS product_id,
           (elem->>'qty')::INT          AS qty
    FROM jsonb_array_elements(p_items) AS elem
  LOOP
    IF v_item.product_id IS NULL OR v_item.qty IS NULL OR v_item.qty <= 0 THEN
      CONTINUE;
    END IF;

    SELECT * INTO v_product
    FROM public.grocery_products
    WHERE id = v_item.product_id AND shop_id = p_store_id;

    IF v_product IS NULL THEN CONTINUE; END IF;
    IF v_product.is_available IS FALSE OR v_product.is_hidden IS TRUE THEN CONTINUE; END IF;

    INSERT INTO public.grocery_order_items (
      order_id, product_id, product_name, product_image, brand, unit,
      price_at_order, qty, line_total, availability
    ) VALUES (
      v_order_id, v_product.id, v_product.name, v_product.image_url, v_product.brand,
      v_product.unit, v_product.price, v_item.qty, v_product.price * v_item.qty, 'available'
    );

    v_item_count := v_item_count + 1;
    v_subtotal := v_subtotal + v_product.price * v_item.qty;
    v_eval_items := v_eval_items || jsonb_build_object(
      'product_id', v_product.id, 'category_id', v_product.category_id,
      'brand', v_product.brand, 'qty', v_item.qty,
      'line_total', round(v_product.price * v_item.qty, 2));
  END LOOP;

  IF v_subtotal = 0 THEN
    DELETE FROM public.grocery_orders WHERE id = v_order_id;
    RAISE EXCEPTION 'NO_ORDERABLE_ITEMS';
  END IF;

  v_check := public.promo_compute_delivery(p_store_id, p_lat, p_lng, v_subtotal, v_item_count);
  IF COALESCE((v_check->>'serviceable')::boolean, true) IS NOT TRUE THEN
    DELETE FROM public.grocery_orders WHERE id = v_order_id;
    RAISE EXCEPTION '%', COALESCE(v_check->>'reason', 'OUTSIDE_SERVICE_AREA');
  END IF;

  v_min_order := COALESCE((v_check->>'min_order_value')::numeric, 0);
  IF v_min_order > 0 AND v_subtotal < v_min_order THEN
    DELETE FROM public.grocery_orders WHERE id = v_order_id;
    RAISE EXCEPTION 'MINIMUM_ORDER_NOT_MET';
  END IF;

  v_delivery := COALESCE((v_check->>'delivery_charge')::numeric, 0);

  -- Apply a coupon atomically (row lock inside the engine).
  -- NOTE: this SELECT must run even for an empty code — it ASSIGNS v_coupon
  -- (to a NULL row) so the UPDATE/INSERT below can safely read v_coupon.id.
  SELECT * INTO v_coupon FROM public.promo_coupons WHERE code = v_coupon_code;
  IF v_coupon.id IS NOT NULL THEN
    v_eval := public.promo_evaluate_coupon(
      v_coupon.id, v_customer, p_store_id, v_subtotal, v_eval_items, v_delivery, true);
    IF COALESCE((v_eval->>'valid')::boolean, false) IS NOT TRUE THEN
      DELETE FROM public.grocery_orders WHERE id = v_order_id;
      RAISE EXCEPTION '%', COALESCE(v_eval->>'reason', 'COUPON_INVALID');
    END IF;
    v_product_discount := COALESCE((v_eval->>'product_discount')::numeric, 0);
    v_delivery_discount := COALESCE((v_eval->>'delivery_discount')::numeric, 0);
    v_discount_total := round(v_product_discount + v_delivery_discount, 2);
  END IF;

  v_total := round(v_subtotal - v_product_discount + (v_delivery - v_delivery_discount), 2);
  IF v_total < 0 THEN v_total := 0; END IF;

  UPDATE public.grocery_orders
    SET order_no = 'OD-GROCERY-' || lpad(v_order_id::text, 5, '0'),
        subtotal = v_subtotal, delivery_charge = v_delivery, total = v_total,
        coupon_id = v_coupon.id, coupon_code = COALESCE(v_coupon.code, ''),
        product_discount = v_product_discount, delivery_discount = v_delivery_discount,
        discount_total = v_discount_total, updated_at = now()
    WHERE id = v_order_id;

  IF v_coupon.id IS NOT NULL THEN
    INSERT INTO public.promo_redemptions (
      coupon_id, customer_id, order_id, store_id, code, subtotal,
      product_discount, delivery_discount, total_discount, status
    ) VALUES (
      v_coupon.id, v_customer, v_order_id, p_store_id, v_coupon.code, v_subtotal,
      v_product_discount, v_delivery_discount, v_discount_total,
      CASE WHEN v_is_online THEN 'reserved' ELSE 'applied' END
    );
  END IF;

  PERFORM public.grocery_record_history(v_order_id, NULL, v_initial_status, 'customer', 'Order placed', v_customer);

  PERFORM public.grocery_notify('ORDER_RECEIVED', v_customer, v_order_id,
    'Order received',
    CASE WHEN v_is_online
      THEN 'Your order has been received. Please complete the payment to confirm it.'
      ELSE 'Your order has been received and is waiting for store confirmation.'
    END);

  IF NOT v_is_online THEN
    PERFORM public.grocery_notify('NEW_ORDER', v_store.store_owner_id, v_order_id,
      'New Grocery Order',
      'A new grocery order has been received from ' || COALESCE(p_customer_name, 'Customer') || '.');
    PERFORM public.grocery_notify('NEW_ORDER', (SELECT id FROM auth.users WHERE email = '7398500509@onedistrict.app'), v_order_id,
      'New Grocery Order',
      'A new grocery order has been received.');
  END IF;

  RETURN jsonb_build_object(
    'order_id', v_order_id,
    'order_no', 'OD-GROCERY-' || lpad(v_order_id::text, 5, '0'),
    'total', v_total, 'subtotal', v_subtotal, 'delivery_charge', v_delivery,
    'product_discount', v_product_discount, 'delivery_discount', v_delivery_discount,
    'discount_total', v_discount_total, 'coupon_code', COALESCE(v_coupon.code, ''));
END $fn$;

GRANT EXECUTE ON FUNCTION public.grocery_place_order(
  BIGINT, TEXT, TEXT, TEXT, TEXT, TEXT, DOUBLE PRECISION, DOUBLE PRECISION, TEXT, TEXT, JSONB, TEXT)
  TO authenticated;
