-- ============================================================
-- 055 — Grocery min-order uses the PRE-DISCOUNT value + restore
--       the admin DELETE policy on grocery_orders.
--
-- 1. Minimum-order rule is now evaluated against the printed (MRP)
--    cart value, matching what the checkout screen shows as
--    "Item total" — NOT the discounted subtotal. Fixes carts that
--    looked below the minimum even when the item total was above it.
--
-- 2. Re-adds the grocery_orders DELETE policy so the admin can
--    permanently remove orders from Grocery Management. Migration
--    018 created this policy but it is missing from the live DB.
--    Order items / history / delivery details / support requests /
--    promo redemptions are removed via ON DELETE CASCADE.
-- ============================================================

-- ─────────────────────────────────────────────────────────────
-- 1. DELETE policy (admin only)
-- ─────────────────────────────────────────────────────────────
ALTER TABLE public.grocery_orders ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Admins can delete grocery orders" ON public.grocery_orders;
CREATE POLICY "Admins can delete grocery orders" ON public.grocery_orders
  FOR DELETE USING (
    auth.role() = 'authenticated' AND (
      auth.jwt() ->> 'is_admin' = 'true'
      OR auth.jwt() ->> 'email' = '7398500509@onedistrict.app'
    )
  );

-- ─────────────────────────────────────────────────────────────
-- 2. grocery_place_order — min-order check on pre-discount value
--    (identical to 048 except for v_subtotal_mrp accumulation and
--    the min-order comparison)
-- ─────────────────────────────────────────────────────────────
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
  v_subtotal_mrp NUMERIC := 0;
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
    -- Pre-discount (printed MRP) value: MRP when it genuinely sits above the
    -- selling price, otherwise the selling price.
    v_subtotal_mrp := v_subtotal_mrp
      + GREATEST(COALESCE(v_product.mrp, 0), v_product.price) * v_item.qty;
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
  -- Compare the minimum against the PRE-DISCOUNT value (matches the checkout UI).
  IF v_min_order > 0 AND v_subtotal_mrp < v_min_order THEN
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
