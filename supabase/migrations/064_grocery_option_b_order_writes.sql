-- ===========================================================================
-- 064_grocery_option_b_order_writes.sql
--
-- OPTION B — order-writing RPCs bill MRP by default, the app price only when
-- the customer applies the OneDistrict SPECIAL DISCOUNT.
--
--   * grocery_place_order  — new `p_apply_special_discount` flag; `total` is
--     now built from `product_collected` (MRP by default, app price when the
--     flag is set). COD is gated behind the `cod_enabled` admin toggle.
--   * grocery_customer_edit — keeps the MRP/app-price basis when re-pricing.
--   * grocery_review_items  — refunds remeasured against the same basis.
--
-- The old 12-argument grocery_place_order signature is dropped so there is no
-- ambiguous overload. `p_apply_special_discount` defaults to FALSE, so a client
-- that has not yet been updated keeps the safe MRP behaviour.
--
-- Apply: supabase db query --linked -f supabase/migrations/064_grocery_option_b_order_writes.sql
-- ===========================================================================

-- ---------------------------------------------------------------------------
-- 0. Drop the previous signature (it had no p_apply_special_discount).
-- ---------------------------------------------------------------------------
DROP FUNCTION IF EXISTS public.grocery_place_order(
  BIGINT, TEXT, TEXT, TEXT, TEXT, TEXT, DOUBLE PRECISION, DOUBLE PRECISION,
  TEXT, TEXT, JSONB, TEXT);

-- ---------------------------------------------------------------------------
-- 1. grocery_place_order — Option B + COD gate
-- ---------------------------------------------------------------------------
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
  p_coupon_code TEXT DEFAULT NULL,
  p_apply_special_discount BOOLEAN DEFAULT FALSE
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
  v_product_collected NUMERIC := 0;
  v_special BOOLEAN := COALESCE(p_apply_special_discount, false);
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
  v_cod_enabled BOOLEAN;
BEGIN
  IF v_customer IS NULL THEN RAISE EXCEPTION 'LOGIN_REQUIRED'; END IF;
  IF p_store_id IS NULL OR p_items IS NULL OR jsonb_array_length(p_items) = 0 THEN
    RAISE EXCEPTION 'INVALID_ORDER';
  END IF;

  -- COD can be switched off by the admin at any time.
  IF COALESCE(p_payment_method, 'cod') = 'cod' THEN
    v_cod_enabled := COALESCE((SELECT (value)::boolean FROM public.grocery_config
                                WHERE key = 'cod_enabled'), true);
    IF v_cod_enabled IS NOT TRUE THEN
      RAISE EXCEPTION 'COD_DISABLED';
    END IF;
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
      payment_method, payment_status, status, delivery_charge, special_discount_applied
    ) VALUES (
      v_customer, p_store_id, COALESCE(p_order_type, 'normal'),
      COALESCE(NULLIF(p_customer_name, ''), 'Customer'),
      COALESCE(p_customer_phone, ''),
      COALESCE(p_address, ''), COALESCE(p_landmark, ''), p_lat, p_lng, COALESCE(p_instructions, ''),
      COALESCE(p_payment_method, 'cod'), 'pending', v_initial_status, 0, v_special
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
  -- Compare the minimum against the PRE-DISCOUNT (MRP) value (matches the UI).
  IF v_min_order > 0 AND v_subtotal_mrp < v_min_order THEN
    DELETE FROM public.grocery_orders WHERE id = v_order_id;
    RAISE EXCEPTION 'MINIMUM_ORDER_NOT_MET';
  END IF;

  v_delivery := COALESCE((v_check->>'delivery_charge')::numeric, 0);

  -- Apply a coupon atomically (row lock inside the engine).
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

  -- Option B: the customer pays the MRP value by default, the app price only
  -- when the special discount is applied.
  v_product_collected := CASE WHEN v_special THEN v_subtotal ELSE v_subtotal_mrp END;
  v_total := round(v_product_collected - v_product_discount
                   + (v_delivery - v_delivery_discount), 2);
  IF v_total < 0 THEN v_total := 0; END IF;

  UPDATE public.grocery_orders
    SET order_no = 'OD-GROCERY-' || lpad(v_order_id::text, 5, '0'),
        subtotal = v_subtotal,
        mrp_subtotal = v_subtotal_mrp,
        product_collected = v_product_collected,
        special_discount_applied = v_special,
        delivery_charge = v_delivery, total = v_total,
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
    -- Partner-first flow: let nearby online partners see / claim it right away.
    PERFORM public.grocery_notify_nearby_partners(v_order_id);
  END IF;

  RETURN jsonb_build_object(
    'order_id', v_order_id,
    'order_no', 'OD-GROCERY-' || lpad(v_order_id::text, 5, '0'),
    'total', v_total, 'subtotal', v_subtotal, 'mrp_subtotal', v_subtotal_mrp,
    'product_collected', v_product_collected,
    'special_discount_applied', v_special,
    'delivery_charge', v_delivery,
    'product_discount', v_product_discount, 'delivery_discount', v_delivery_discount,
    'discount_total', v_discount_total, 'coupon_code', COALESCE(v_coupon.code, ''));
END $fn$;

GRANT EXECUTE ON FUNCTION public.grocery_place_order(
  BIGINT, TEXT, TEXT, TEXT, TEXT, TEXT, DOUBLE PRECISION, DOUBLE PRECISION,
  TEXT, TEXT, JSONB, TEXT, BOOLEAN)
  TO authenticated;

-- ---------------------------------------------------------------------------
-- 2. grocery_customer_edit — keep the MRP/app-price basis when re-pricing.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.grocery_customer_edit(
  p_order_id BIGINT, p_items JSONB, p_address TEXT, p_landmark TEXT,
  p_lat DOUBLE PRECISION DEFAULT NULL, p_lng DOUBLE PRECISION DEFAULT NULL,
  p_instructions TEXT DEFAULT NULL)
RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
  v_order RECORD;
  v_item JSONB;
  v_product RECORD;
  v_qty INT;
  v_subtotal NUMERIC := 0;
  v_subtotal_mrp NUMERIC := 0;
  v_product_collected NUMERIC := 0;
  v_customer UUID := auth.uid();
  v_total NUMERIC;
BEGIN
  SELECT * INTO v_order FROM public.grocery_orders WHERE id = p_order_id AND customer_id = v_customer;
  IF v_order.id IS NULL THEN RAISE EXCEPTION 'ORDER_NOT_FOUND'; END IF;
  IF v_order.status > 'PENDING_STORE_APPROVAL' THEN
    RAISE EXCEPTION 'ORDER_LOCKED';
  END IF;
  IF p_items IS NULL OR jsonb_array_length(p_items) = 0 THEN RAISE EXCEPTION 'INVALID_ORDER'; END IF;

  DELETE FROM public.grocery_order_items WHERE order_id = p_order_id;
  FOR v_item IN SELECT * FROM jsonb_array_elements(p_items) LOOP
    v_qty := (v_item->>'qty')::int;
    IF v_qty IS NULL OR v_qty < 1 THEN CONTINUE; END IF;
    SELECT id, name, image_url, brand, unit, price, mrp, is_available, is_hidden
      INTO v_product FROM public.grocery_products WHERE id = (v_item->>'product_id')::bigint AND shop_id = v_order.store_id;
    IF v_product.id IS NULL OR v_product.is_available IS NOT TRUE OR v_product.is_hidden IS TRUE THEN CONTINUE; END IF;
    INSERT INTO grocery_order_items (order_id, product_id, product_name, product_image, brand, unit, price_at_order, qty, line_total, availability)
    VALUES (p_order_id, v_product.id, v_product.name, v_product.image_url, v_product.brand, v_product.unit, v_product.price, v_qty, v_product.price * v_qty, 'available');
    v_subtotal := v_subtotal + v_product.price * v_qty;
    v_subtotal_mrp := v_subtotal_mrp + GREATEST(COALESCE(v_product.mrp, 0), v_product.price) * v_qty;
  END LOOP;
  IF v_subtotal = 0 THEN RAISE EXCEPTION 'NO_ORDERABLE_ITEMS'; END IF;

  v_product_collected := CASE WHEN COALESCE(v_order.special_discount_applied, false)
                              THEN v_subtotal ELSE v_subtotal_mrp END;
  v_total := v_product_collected + v_order.delivery_charge;
  UPDATE grocery_orders
    SET subtotal = v_subtotal, mrp_subtotal = v_subtotal_mrp,
        product_collected = v_product_collected, total = v_total,
        delivery_address = COALESCE(p_address, delivery_address),
        delivery_landmark = COALESCE(p_landmark, delivery_landmark),
        delivery_lat = COALESCE(p_lat, delivery_lat),
        delivery_lng = COALESCE(p_lng, delivery_lng),
        delivery_instructions = COALESCE(p_instructions, delivery_instructions),
        updated_at = now()
    WHERE id = p_order_id;

  PERFORM grocery_record_history(p_order_id, 'PENDING_STORE_APPROVAL', 'PENDING_STORE_APPROVAL', 'customer', 'Order edited by customer', v_customer);
  PERFORM grocery_notify('ORDER_UPDATED', (SELECT store_owner_id FROM grocery_shops WHERE id = v_order.store_id), p_order_id,
    'Order updated', 'A customer updated their order.');
  PERFORM grocery_notify('ORDER_UPDATED', (SELECT id FROM auth.users WHERE email = '7398500509@onedistrict.app'), p_order_id,
    'Order updated', 'A customer updated their order.');

  RETURN jsonb_build_object('order_id', p_order_id, 'subtotal', v_subtotal,
    'product_collected', v_product_collected, 'total', v_total);
END $$;

GRANT EXECUTE ON FUNCTION grocery_customer_edit(BIGINT, JSONB, TEXT, TEXT, DOUBLE PRECISION, DOUBLE PRECISION, TEXT) TO authenticated;

-- ---------------------------------------------------------------------------
-- 3. grocery_review_items — refund measured against the Option-B basis.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.grocery_review_items(p_order_id BIGINT, p_items JSONB)
RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
  v_order RECORD;
  v_item JSONB;
  v_oi RECORD;
  v_store RECORD;
  v_available_count INT := 0;
  v_unavailable_count INT := 0;
  v_total_count INT := 0;
  v_new_subtotal NUMERIC := 0;
  v_new_mrp NUMERIC := 0;
  v_new_collected NUMERIC := 0;
  v_new_total NUMERIC := 0;
  v_paid NUMERIC := 0;
  v_refund NUMERIC := 0;
  v_new_status TEXT;
  v_role TEXT;
  v_customer UUID;
BEGIN
  SELECT * INTO v_order FROM public.grocery_orders WHERE id = p_order_id;
  IF v_order.id IS NULL THEN RAISE EXCEPTION 'ORDER_NOT_FOUND'; END IF;

  SELECT * INTO v_store FROM public.grocery_shops WHERE id = v_order.store_id;
  IF NOT (
    v_store.store_owner_id = auth.uid()
    OR auth.jwt() ->> 'is_admin' = 'true'
    OR auth.jwt() ->> 'email' = '7398500509@onedistrict.app'
  ) THEN RAISE EXCEPTION 'UNAUTHORIZED'; END IF;

  IF v_order.status NOT IN ('STORE_ACCEPTED', 'PREPARING', 'DELIVERY_CONFIRMED') THEN
    RAISE EXCEPTION 'INVALID_STATUS: %', v_order.status;
  END IF;

  v_customer := v_order.customer_id;
  v_role := CASE WHEN auth.jwt() ->> 'is_admin' = 'true' OR auth.jwt() ->> 'email' = '7398500509@onedistrict.app' THEN 'admin' ELSE 'store' END;

  FOR v_item IN SELECT * FROM jsonb_array_elements(p_items) LOOP
    v_total_count := v_total_count + 1;
    v_oi := NULL;
    SELECT * INTO v_oi FROM public.grocery_order_items
      WHERE id = (v_item->>'item_id')::bigint AND order_id = p_order_id;
    IF v_oi.id IS NULL THEN CONTINUE; END IF;

    IF (v_item->>'available')::boolean = true THEN
      UPDATE public.grocery_order_items
         SET availability = 'available', is_customer_approved = true
       WHERE id = v_oi.id;
      v_available_count := v_available_count + 1;
    ELSE
      UPDATE public.grocery_order_items
         SET availability = 'unavailable', is_customer_approved = false
       WHERE id = v_oi.id;
      v_unavailable_count := v_unavailable_count + 1;
    END IF;
  END LOOP;

  -- Re-price from the surviving lines on both bases.
  SELECT
    COALESCE(SUM(price_at_order * qty), 0),
    COALESCE(SUM(GREATEST(COALESCE(mrp_at_order, 0), price_at_order) * qty), 0)
    INTO v_new_subtotal, v_new_mrp
    FROM public.grocery_order_items
   WHERE order_id = p_order_id AND availability = 'available';

  v_new_status := v_order.status;

  IF v_available_count = 0 THEN
    v_new_subtotal := 0;
    v_new_mrp := 0;
    v_new_collected := 0;
    v_new_total := 0;
    v_new_status := 'STORE_REJECTED';
  ELSE
    v_new_collected := CASE WHEN COALESCE(v_order.special_discount_applied, false)
                            THEN v_new_subtotal ELSE v_new_mrp END;
    v_new_total := v_new_collected + v_order.delivery_charge;
  END IF;

  -- Refund = what the customer actually paid minus the new order value.
  IF v_order.payment_status = 'paid' AND v_order.payment_method = 'online' THEN
    v_paid := COALESCE(NULLIF(v_order.paid_amount, 0), v_order.total);
    v_refund := GREATEST(0, ROUND(v_paid - v_new_total, 2));
  ELSE
    v_refund := 0;
  END IF;

  UPDATE public.grocery_orders
     SET subtotal = v_new_subtotal,
         mrp_subtotal = v_new_mrp,
         product_collected = v_new_collected,
         total = v_new_total,
         status = v_new_status,
         refund_amount = v_refund,
         refund_status = CASE
             WHEN v_refund <= 0 THEN 'none'
             WHEN refunded_amount >= v_refund THEN 'processed'
             ELSE 'pending' END,
         updated_at = now()
   WHERE id = p_order_id;

  PERFORM public.grocery_record_history(
    p_order_id, v_order.status, v_new_status, v_role,
    CASE WHEN v_unavailable_count > 0
      THEN v_unavailable_count || ' item(s) unavailable — order proceeds' ||
           CASE WHEN v_refund > 0 THEN '; refund of Rs ' || v_refund || ' initiated' ELSE '' END
      ELSE 'Order reviewed: all items available' END,
    auth.uid());

  IF v_unavailable_count > 0 THEN
    PERFORM public.grocery_notify('ITEM_UNAVAILABLE', v_customer, p_order_id,
      'Some items unavailable',
      v_unavailable_count || ' item(s) were out of stock and have been removed.' ||
      CASE WHEN v_refund > 0 THEN ' A refund of Rs ' || v_refund || ' has been initiated.' ELSE '' END);
    PERFORM public.grocery_notify('ORDER_UPDATED', v_customer, p_order_id,
      'Order updated', 'Your updated order total is Rs ' || v_new_total || '.');
  ELSE
    PERFORM public.grocery_notify('ORDER_UPDATED', v_customer, p_order_id,
      'Order confirmed available', 'All items in your order are available.');
  END IF;

  RETURN jsonb_build_object(
    'order_id', p_order_id,
    'status', v_new_status,
    'available_count', v_available_count,
    'unavailable_count', v_unavailable_count,
    'total_count', v_total_count,
    'subtotal', v_new_subtotal,
    'product_collected', v_new_collected,
    'total', v_new_total,
    'refund_amount', v_refund,
    'refund_status', CASE WHEN v_refund > 0 THEN 'pending' ELSE 'none' END,
    'refund_pending', (v_refund > 0));
END $$;

GRANT EXECUTE ON FUNCTION public.grocery_review_items(BIGINT, JSONB) TO authenticated;

DO $$ BEGIN
  RAISE NOTICE '064: Option-B order writes (MRP default) + COD gate ready.';
END $$;
