-- ============================================================
-- GROCERY PAYMENT GATE + CLEAN NOTIFICATION TEXTS
-- Run via: supabase db query --file supabase/migrations/028_grocery_payment_gate.sql
--
-- Changes:
--  1. Online orders start as AWAITING_PAYMENT (store not notified).
--  2. On payment success, grocery-verify calls
--     grocery_confirm_online_payment() which flips status to
--     PENDING_STORE_APPROVAL and notifies store + admin.
--  3. All notification bodies stripped of "#" order-number refs.
--     Just clean text: "Order received", "Order accepted", etc.
-- ============================================================

-- ─────────────────────────────────────────────────────────────
-- 1. PLACE ORDER — online = AWAITING_PAYMENT; no store notify.
-- ─────────────────────────────────────────────────────────────
CREATE OR REPLACE FUNCTION grocery_place_order(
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
  p_items JSONB
) RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER AS $$
DECLARE
  v_order_id BIGINT;
  v_subtotal NUMERIC := 0;
  v_delivery NUMERIC := 0;
  v_total NUMERIC := 0;
  v_item JSONB;
  v_product RECORD;
  v_qty INT;
  v_store RECORD;
  v_radius NUMERIC;
  v_dist DOUBLE PRECISION;
  v_customer UUID := auth.uid();
  v_free_threshold NUMERIC;
  v_initial_status TEXT;
  v_is_online BOOLEAN;
BEGIN
  IF v_customer IS NULL THEN RAISE EXCEPTION 'LOGIN_REQUIRED'; END IF;
  IF p_store_id IS NULL OR p_items IS NULL OR jsonb_array_length(p_items) = 0 THEN
    RAISE EXCEPTION 'INVALID_ORDER';
  END IF;

  SELECT * INTO v_store FROM grocery_shops WHERE id = p_store_id;
  IF v_store IS NULL THEN RAISE EXCEPTION 'STORE_NOT_FOUND'; END IF;
  IF v_store.operating_status IN ('closed', 'temporarily_unavailable') THEN
    RAISE EXCEPTION 'STORE_CLOSED';
  END IF;
  IF v_store.delivery_available IS FALSE THEN
    RAISE EXCEPTION 'DELIVERY_UNAVAILABLE';
  END IF;

  IF v_store.latitude IS NOT NULL AND v_store.longitude IS NOT NULL AND p_lat IS NOT NULL AND p_lng IS NOT NULL THEN
    SELECT COALESCE((SELECT value::numeric FROM grocery_config WHERE key = 'service_radius_km'), 5) INTO v_radius;
    SELECT grocery_distance_km(v_store.latitude, v_store.longitude, p_lat, p_lng) INTO v_dist;
    IF v_dist > COALESCE(v_radius, 5) THEN
      RAISE EXCEPTION 'OUTSIDE_SERVICE_AREA';
    END IF;
  END IF;

  SELECT COALESCE((SELECT value::numeric FROM grocery_config WHERE key = 'normal_delivery_charge'), 50) INTO v_delivery;
  SELECT COALESCE((SELECT value::numeric FROM grocery_config WHERE key = 'free_delivery_threshold'), 2000) INTO v_free_threshold;

  v_is_online := COALESCE(p_payment_method, 'cod') = 'online';
  v_initial_status := CASE WHEN v_is_online THEN 'AWAITING_PAYMENT' ELSE 'PENDING_STORE_APPROVAL' END;

  BEGIN
    INSERT INTO grocery_orders (
      customer_id, store_id, order_type, customer_name, customer_phone,
      delivery_address, delivery_landmark, delivery_lat, delivery_lng, delivery_instructions,
      payment_method, payment_status, status, delivery_charge
    ) VALUES (
      v_customer, p_store_id, COALESCE(p_order_type, 'normal'),
      COALESCE(NULLIF(p_customer_name, ''), 'Customer'),
      COALESCE(p_customer_phone, ''),
      COALESCE(p_address, ''), COALESCE(p_landmark, ''), p_lat, p_lng, COALESCE(p_instructions, ''),
      COALESCE(p_payment_method, 'cod'), 'pending', v_initial_status, v_delivery
    ) RETURNING id INTO v_order_id;
  EXCEPTION WHEN OTHERS THEN
    RAISE EXCEPTION 'ORDER_CREATE_FAILED';
  END;

  FOR v_item IN SELECT * FROM jsonb_array_elements(p_items) LOOP
    v_qty := (v_item->>'qty')::int;
    IF v_qty IS NULL OR v_qty < 1 THEN CONTINUE; END IF;
    SELECT id, name, image_url, brand, unit, price, is_available, is_hidden
      INTO v_product
      FROM grocery_products WHERE id = (v_item->>'product_id')::bigint AND shop_id = p_store_id;
    IF v_product.id IS NULL THEN CONTINUE; END IF;
    IF v_product.is_available IS NOT TRUE OR v_product.is_hidden IS TRUE THEN
      CONTINUE;
    END IF;
    INSERT INTO grocery_order_items (
      order_id, product_id, product_name, product_image, brand, unit,
      price_at_order, qty, line_total, availability
    ) VALUES (
      v_order_id, v_product.id, v_product.name, v_product.image_url, v_product.brand, v_product.unit,
      v_product.price, v_qty, v_product.price * v_qty, 'available'
    );
    v_subtotal := v_subtotal + v_product.price * v_qty;
  END LOOP;

  IF v_subtotal = 0 THEN
    DELETE FROM grocery_orders WHERE id = v_order_id;
    RAISE EXCEPTION 'NO_ORDERABLE_ITEMS';
  END IF;

  IF v_subtotal >= v_free_threshold THEN v_delivery := 100; ELSE v_delivery := 50; END IF;
  v_total := v_subtotal + v_delivery;

  UPDATE grocery_orders
    SET order_no = 'OD-GROCERY-' || lpad(v_order_id::text, 5, '0'),
        subtotal = v_subtotal, delivery_charge = v_delivery, total = v_total,
        updated_at = now()
    WHERE id = v_order_id;

  PERFORM grocery_record_history(v_order_id, NULL, v_initial_status, 'customer', 'Order placed', v_customer);

  -- Customer always notified (no order-id in text)
  PERFORM grocery_notify('ORDER_RECEIVED', v_customer, v_order_id,
    'Order received',
    CASE WHEN v_is_online
      THEN 'Your order has been received. Please complete the payment to confirm it.'
      ELSE 'Your order has been received and is waiting for store confirmation.'
    END);

  -- Store + admin notified ONLY for COD (online waits for payment)
  IF NOT v_is_online THEN
    PERFORM grocery_notify('NEW_ORDER', store.store_owner_id, v_order_id,
      'New Grocery Order',
      'A new grocery order has been received from ' || COALESCE(p_customer_name, 'Customer') || '.')
      FROM grocery_shops store WHERE store.id = p_store_id;
    PERFORM grocery_notify('NEW_ORDER', (SELECT id FROM auth.users WHERE email = '7398500509@onedistrict.app'), v_order_id,
      'New Grocery Order',
      'A new grocery order has been received.');
  END IF;

  RETURN jsonb_build_object('order_id', v_order_id, 'order_no', 'OD-GROCERY-' || lpad(v_order_id::text, 5, '0'), 'total', v_total, 'subtotal', v_subtotal, 'delivery_charge', v_delivery);
END $$;

GRANT EXECUTE ON FUNCTION grocery_place_order(BIGINT, TEXT, TEXT, TEXT, TEXT, TEXT, DOUBLE PRECISION, DOUBLE PRECISION, TEXT, TEXT, JSONB) TO authenticated;


-- ─────────────────────────────────────────────────────────────
-- 2. CONFIRM ONLINE PAYMENT — flips AWAITING_PAYMENT →
--    PENDING_STORE_APPROVAL and notifies store + admin.
--    Service-role only (called from grocery-verify edge fn).
-- ─────────────────────────────────────────────────────────────
CREATE OR REPLACE FUNCTION grocery_confirm_online_payment(
  p_order_id BIGINT,
  p_payment_id TEXT,
  p_signature TEXT
) RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER AS $$
DECLARE
  v_order RECORD;
  v_store RECORD;
BEGIN
  SELECT * INTO v_order FROM grocery_orders WHERE id = p_order_id;
  IF v_order.id IS NULL THEN RAISE EXCEPTION 'ORDER_NOT_FOUND'; END IF;

  IF v_order.payment_status = 'paid' THEN
    RETURN jsonb_build_object('order_id', p_order_id, 'payment_status', 'paid', 'status', v_order.status);
  END IF;

  UPDATE grocery_orders
    SET payment_status = 'paid',
        gateway_payment_id = COALESCE(p_payment_id, gateway_payment_id),
        gateway_signature = COALESCE(p_signature, gateway_signature),
        updated_at = now()
    WHERE id = p_order_id;

  IF v_order.status = 'AWAITING_PAYMENT' THEN
    UPDATE grocery_orders SET status = 'PENDING_STORE_APPROVAL', updated_at = now() WHERE id = p_order_id;
    PERFORM grocery_record_history(p_order_id, 'AWAITING_PAYMENT', 'PENDING_STORE_APPROVAL', 'system', 'Payment received — order forwarded to store', v_order.customer_id);

    SELECT * INTO v_store FROM grocery_shops WHERE id = v_order.store_id;
    IF v_store.id IS NOT NULL THEN
      PERFORM grocery_notify('NEW_ORDER', v_store.store_owner_id, p_order_id,
        'New Grocery Order', 'A new grocery order has been received.');
    END IF;
    PERFORM grocery_notify('NEW_ORDER', (SELECT id FROM auth.users WHERE email = '7398500509@onedistrict.app'), p_order_id,
      'New Grocery Order', 'A new grocery order has been received.');
  END IF;

  RETURN jsonb_build_object('order_id', p_order_id, 'payment_status', 'paid', 'status', (SELECT status FROM grocery_orders WHERE id = p_order_id));
END $$;

REVOKE EXECUTE ON FUNCTION grocery_confirm_online_payment(BIGINT, TEXT, TEXT) FROM anon, authenticated;


-- ─────────────────────────────────────────────────────────────
-- 3. ADVANCE STATUS CORE — clean notification texts (no #)
-- ─────────────────────────────────────────────────────────────
CREATE OR REPLACE FUNCTION grocery_advance_status_core(
  p_order_id BIGINT,
  p_action TEXT,
  p_note TEXT DEFAULT '',
  p_delivery_name TEXT DEFAULT '',
  p_delivery_phone TEXT DEFAULT ''
) RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER AS $$
DECLARE
  v_order RECORD;
  v_from TEXT;
  v_to TEXT;
  v_role TEXT;
  v_note TEXT := COALESCE(p_note, '');
  v_customer UUID;
  v_store RECORD;
BEGIN
  SELECT * INTO v_order FROM grocery_orders WHERE id = p_order_id;
  IF v_order.id IS NULL THEN RAISE EXCEPTION 'ORDER_NOT_FOUND'; END IF;
  SELECT * INTO v_store FROM grocery_shops WHERE id = v_order.store_id;
  IF NOT (
    v_store.store_owner_id = auth.uid()
    OR auth.jwt() ->> 'is_admin' = 'true'
    OR auth.jwt() ->> 'email' = '7398500509@onedistrict.app'
  ) THEN RAISE EXCEPTION 'UNAUTHORIZED'; END IF;

  v_role := CASE WHEN auth.jwt() ->> 'is_admin' = 'true' OR auth.jwt() ->> 'email' = '7398500509@onedistrict.app' THEN 'admin' ELSE 'store' END;
  v_customer := v_order.customer_id;
  v_from := v_order.status;

  CASE p_action
    WHEN 'accept' THEN
      IF v_from <> 'PENDING_STORE_APPROVAL' THEN RAISE EXCEPTION 'INVALID_TRANSITION'; END IF;
      v_to := 'STORE_ACCEPTED';
      PERFORM grocery_record_history(p_order_id, v_from, v_to, v_role, CASE WHEN v_note = '' THEN 'Order accepted by store' ELSE v_note END, auth.uid());
      PERFORM grocery_notify('ORDER_ACCEPTED', v_customer, p_order_id, 'Order accepted', 'Your order has been accepted by the store.');
    WHEN 'reject' THEN
      IF v_from <> 'PENDING_STORE_APPROVAL' THEN RAISE EXCEPTION 'INVALID_TRANSITION'; END IF;
      v_to := 'STORE_REJECTED';
      PERFORM grocery_record_history(p_order_id, v_from, v_to, v_role, CASE WHEN v_note = '' THEN 'Order rejected by store' ELSE v_note END, auth.uid());
      PERFORM grocery_notify('ORDER_REJECTED', v_customer, p_order_id, 'Order rejected', 'Your order was rejected by the store.');
    WHEN 'start_preparing' THEN
      IF v_from <> 'STORE_ACCEPTED' THEN RAISE EXCEPTION 'INVALID_TRANSITION'; END IF;
      v_to := 'PREPARING';
      PERFORM grocery_record_history(p_order_id, v_from, v_to, v_role, CASE WHEN v_note = '' THEN 'Preparation started' ELSE v_note END, auth.uid());
      PERFORM grocery_notify('ORDER_PREPARING', v_customer, p_order_id, 'Preparing', 'Your order is being prepared.');
    WHEN 'mark_packed' THEN
      IF v_from <> 'PREPARING' THEN RAISE EXCEPTION 'INVALID_TRANSITION'; END IF;
      v_to := 'PACKED';
      PERFORM grocery_record_history(p_order_id, v_from, v_to, v_role, CASE WHEN v_note = '' THEN 'Order packed' ELSE v_note END, auth.uid());
      PERFORM grocery_notify('ORDER_PACKED', v_customer, p_order_id, 'Order packed', 'Your order has been packed.');
    WHEN 'out_for_delivery' THEN
      IF v_from <> 'PACKED' THEN RAISE EXCEPTION 'INVALID_TRANSITION'; END IF;
      v_to := 'OUT_FOR_DELIVERY';
      INSERT INTO grocery_delivery_details (order_id, delivery_person_name, delivery_person_phone, dispatched_at)
      VALUES (p_order_id, COALESCE(p_delivery_name, ''), COALESCE(p_delivery_phone, ''), now())
      ON CONFLICT (order_id) DO UPDATE SET
        delivery_person_name = EXCLUDED.delivery_person_name,
        delivery_person_phone = EXCLUDED.delivery_person_phone,
        dispatched_at = now(), failed_at = NULL, failure_reason = '', delivered_at = NULL;
      PERFORM grocery_record_history(p_order_id, v_from, v_to, v_role, CASE WHEN v_note = '' THEN 'Order out for delivery' ELSE v_note END, auth.uid());
      PERFORM grocery_notify('ORDER_OUT_FOR_DELIVERY', v_customer, p_order_id, 'Out for delivery', 'Your order is out for delivery.');
    WHEN 'delivered' THEN
      IF v_from <> 'OUT_FOR_DELIVERY' THEN RAISE EXCEPTION 'INVALID_TRANSITION'; END IF;
      v_to := 'DELIVERED';
      INSERT INTO grocery_delivery_details (order_id, delivered_at)
      VALUES (p_order_id, now())
      ON CONFLICT (order_id) DO UPDATE SET delivered_at = now();
      PERFORM grocery_record_history(p_order_id, v_from, v_to, v_role, CASE WHEN v_note = '' THEN 'Order delivered' ELSE v_note END, auth.uid());
      PERFORM grocery_notify('ORDER_DELIVERED', v_customer, p_order_id, 'Delivered', 'Your order has been delivered.');
    WHEN 'delivery_failed' THEN
      IF v_from NOT IN ('OUT_FOR_DELIVERY', 'PACKED') THEN RAISE EXCEPTION 'INVALID_TRANSITION'; END IF;
      v_to := 'DELIVERY_FAILED';
      INSERT INTO grocery_delivery_details (order_id, failed_at, failure_reason)
      VALUES (p_order_id, now(), v_note)
      ON CONFLICT (order_id) DO UPDATE SET failed_at = now(), failure_reason = v_note;
      PERFORM grocery_record_history(p_order_id, v_from, v_to, v_role, CASE WHEN v_note = '' THEN 'Delivery failed' ELSE v_note END, auth.uid());
      PERFORM grocery_notify('DELIVERY_FAILED', v_customer, p_order_id, 'Delivery failed', 'Your order could not be delivered.');
    WHEN 'add_delay' THEN
      v_to := v_from;
      UPDATE grocery_orders SET delay_reason = v_note, updated_at = now() WHERE id = p_order_id;
      PERFORM grocery_record_history(p_order_id, v_from, v_from, v_role, CASE WHEN v_note = '' THEN 'Order delayed' ELSE v_note END, auth.uid());
      PERFORM grocery_notify('ORDER_DELAYED', v_customer, p_order_id, 'Order delayed', 'Your order has been delayed. ' || v_note);
      PERFORM grocery_notify('ORDER_DELAYED', (SELECT id FROM auth.users WHERE email = '7398500509@onedistrict.app'), p_order_id,
        'Order delayed', 'A grocery order has been delayed. ' || v_note);
    ELSE
      RAISE EXCEPTION 'UNKNOWN_ACTION';
  END CASE;

  IF v_to <> v_from THEN
    UPDATE grocery_orders SET status = v_to, updated_at = now() WHERE id = p_order_id;
  END IF;

  -- Store owner notification (clean text)
  IF p_action IN ('accept','reject','start_preparing','mark_packed','out_for_delivery','delivered','delivery_failed') THEN
    PERFORM grocery_notify(
      CASE p_action
        WHEN 'accept' THEN 'ORDER_ACCEPTED' WHEN 'reject' THEN 'ORDER_REJECTED'
        WHEN 'start_preparing' THEN 'ORDER_PREPARING' WHEN 'mark_packed' THEN 'ORDER_PACKED'
        WHEN 'out_for_delivery' THEN 'ORDER_OUT_FOR_DELIVERY'
        WHEN 'delivered' THEN 'ORDER_DELIVERED'
        WHEN 'delivery_failed' THEN 'DELIVERY_FAILED' END,
      v_store.store_owner_id, p_order_id,
      'Order ' || replace(v_to, '_', ' '),
      'Order is now ' || replace(v_to, '_', ' ') || '.'
    );
  END IF;

  -- Admin see-through (clean text)
  IF p_action IN ('accept','reject','start_preparing','mark_packed','out_for_delivery','delivered','delivery_failed') THEN
    PERFORM grocery_notify(
      CASE p_action
        WHEN 'delivered' THEN 'ORDER_DELIVERED' WHEN 'delivery_failed' THEN 'DELIVERY_FAILED'
        WHEN 'accept' THEN 'ORDER_ACCEPTED' WHEN 'reject' THEN 'ORDER_REJECTED'
        WHEN 'start_preparing' THEN 'ORDER_PREPARING' WHEN 'mark_packed' THEN 'ORDER_PACKED'
        WHEN 'out_for_delivery' THEN 'ORDER_OUT_FOR_DELIVERY' END,
      (SELECT id FROM auth.users WHERE email = '7398500509@onedistrict.app'), p_order_id,
      'Order ' || replace(v_to, '_', ' '),
      'Order is now ' || replace(v_to, '_', ' ') || '.');
  END IF;

  RETURN jsonb_build_object('order_id', p_order_id, 'from', v_from, 'to', v_to);
END $$;

GRANT EXECUTE ON FUNCTION grocery_advance_status_core(BIGINT, TEXT, TEXT, TEXT, TEXT) TO authenticated;


-- ─────────────────────────────────────────────────────────────
-- 4. WRAPPER — unchanged logic, delegates to core
-- ─────────────────────────────────────────────────────────────
CREATE OR REPLACE FUNCTION grocery_advance_status(
  p_order_id BIGINT,
  p_action TEXT,
  p_note TEXT DEFAULT '',
  p_delivery_name TEXT DEFAULT '',
  p_delivery_phone TEXT DEFAULT ''
) RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER AS $$
DECLARE
  v_uid UUID := auth.uid();
  v_status TEXT := (SELECT status FROM grocery_orders WHERE id = p_order_id);
BEGIN
  INSERT INTO grocery_push_log (recipient, order_id, action, result, error)
  VALUES (
    v_uid, p_order_id, 'advance:' || COALESCE(p_action, ''),
    'attempt',
    'uid=' || COALESCE(v_uid::text, 'null') ||
    ' email=' || COALESCE(auth.jwt() ->> 'email', 'null') ||
    ' is_admin=' || COALESCE(auth.jwt() ->> 'is_admin', 'null') ||
    ' order_status=' || COALESCE(v_status, 'null')
  );
  RETURN grocery_advance_status_core(p_order_id, p_action, p_note, p_delivery_name, p_delivery_phone);
EXCEPTION WHEN OTHERS THEN
  INSERT INTO grocery_push_log (recipient, order_id, action, result, error)
  VALUES (v_uid, p_order_id, 'advance:' || COALESCE(p_action, ''), 'error', SQLERRM || ' [' || SQLSTATE || ']');
  RAISE;
END $$;

GRANT EXECUTE ON FUNCTION grocery_advance_status(BIGINT, TEXT, TEXT, TEXT, TEXT) TO authenticated;


-- ─────────────────────────────────────────────────────────────
-- 5. CUSTOMER CANCEL — allow AWAITING_PAYMENT + clean text
-- ─────────────────────────────────────────────────────────────
CREATE OR REPLACE FUNCTION grocery_customer_cancel(p_order_id BIGINT) RETURNS BOOLEAN
LANGUAGE plpgsql SECURITY DEFINER AS $$
DECLARE
  v_order RECORD;
  v_store RECORD;
BEGIN
  SELECT * INTO v_order FROM grocery_orders WHERE id = p_order_id AND customer_id = auth.uid();
  IF v_order.id IS NULL THEN RAISE EXCEPTION 'ORDER_NOT_FOUND'; END IF;
  IF v_order.status NOT IN ('AWAITING_PAYMENT', 'PENDING_STORE_APPROVAL', 'WAITING_FOR_CUSTOMER_CONFIRMATION') THEN
    RAISE EXCEPTION 'ORDER_LOCKED';
  END IF;
  UPDATE grocery_orders SET status = 'CUSTOMER_CANCELLED', updated_at = now() WHERE id = p_order_id;
  PERFORM grocery_record_history(p_order_id, v_order.status, 'CUSTOMER_CANCELLED', 'customer', 'Cancelled by customer', auth.uid());
  SELECT * INTO v_store FROM grocery_shops WHERE id = v_order.store_id;
  PERFORM grocery_notify('ORDER_CANCELLED', v_store.store_owner_id, p_order_id, 'Order cancelled', 'A customer order has been cancelled.');
  PERFORM grocery_notify('ORDER_CANCELLED', (SELECT id FROM auth.users WHERE email = '7398500509@onedistrict.app'), p_order_id, 'Order cancelled', 'A customer order has been cancelled.');
  RETURN true;
END $$;

GRANT EXECUTE ON FUNCTION grocery_customer_cancel(BIGINT) TO authenticated;


-- ─────────────────────────────────────────────────────────────
-- 6. CUSTOMER CONFIRM UPDATED ORDER — clean text
-- ─────────────────────────────────────────────────────────────
CREATE OR REPLACE FUNCTION grocery_customer_confirm(p_order_id BIGINT, p_accept BOOLEAN)
RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER AS $$
DECLARE
  v_order RECORD;
  v_new_subtotal NUMERIC := 0;
  v_total NUMERIC;
  v_customer UUID := auth.uid();
  v_row RECORD;
BEGIN
  SELECT * INTO v_order FROM grocery_orders WHERE id = p_order_id AND customer_id = v_customer;
  IF v_order.id IS NULL THEN RAISE EXCEPTION 'ORDER_NOT_FOUND'; END IF;
  IF v_order.status <> 'WAITING_FOR_CUSTOMER_CONFIRMATION' THEN
    RAISE EXCEPTION 'INVALID_STATUS: %', v_order.status;
  END IF;

  IF NOT p_accept THEN
    UPDATE grocery_orders SET status = 'CUSTOMER_CANCELLED', updated_at = now() WHERE id = p_order_id;
    PERFORM grocery_record_history(p_order_id, v_order.status, 'CUSTOMER_CANCELLED', 'customer', 'Customer cancelled updated order', v_customer);
    PERFORM grocery_notify('ORDER_CANCELLED', (SELECT store_owner_id FROM grocery_shops WHERE id = v_order.store_id), p_order_id,
      'Order cancelled', 'Customer cancelled the updated order.');
    PERFORM grocery_notify('ORDER_CANCELLED', (SELECT id FROM auth.users WHERE email = '7398500509@onedistrict.app'), p_order_id,
      'Order cancelled', 'Customer cancelled the updated order.');
    RETURN jsonb_build_object('order_id', p_order_id, 'status', 'CUSTOMER_CANCELLED');
  END IF;

  FOR v_row IN SELECT * FROM grocery_order_items WHERE order_id = p_order_id LOOP
    IF v_row.availability = 'replacement_proposed' THEN
      UPDATE grocery_order_items
        SET availability = 'replaced', is_customer_approved = true
        WHERE id = v_row.id;
      v_new_subtotal := v_new_subtotal + COALESCE(v_row.replacement_price, 0) * COALESCE(v_row.replacement_qty, v_row.qty);
    ELSIF v_row.availability IN ('available') THEN
      v_new_subtotal := v_new_subtotal + v_row.price_at_order * v_row.qty;
    END IF;
  END LOOP;

  v_total := v_new_subtotal + v_order.delivery_charge;
  UPDATE grocery_orders SET status = 'STORE_ACCEPTED', subtotal = v_new_subtotal, total = v_total, updated_at = now()
    WHERE id = p_order_id;

  PERFORM grocery_record_history(p_order_id, v_order.status, 'STORE_ACCEPTED', 'customer', 'Customer confirmed updated order', v_customer);
  PERFORM grocery_notify('ORDER_ACCEPTED', (SELECT store_owner_id FROM grocery_shops WHERE id = v_order.store_id), p_order_id,
    'Order confirmed', 'Customer confirmed the updated order. You can start preparing.');
  PERFORM grocery_notify('ORDER_ACCEPTED', (SELECT id FROM auth.users WHERE email = '7398500509@onedistrict.app'), p_order_id,
    'Order confirmed', 'Customer confirmed the updated order.');
  PERFORM grocery_notify('ORDER_UPDATED', v_customer, p_order_id,
    'Order confirmed', 'Your updated order has been confirmed. Total: ' || v_total || ' rupees.');

  RETURN jsonb_build_object('order_id', p_order_id, 'status', 'STORE_ACCEPTED', 'subtotal', v_new_subtotal, 'total', v_total);
END $$;

GRANT EXECUTE ON FUNCTION grocery_customer_confirm(BIGINT, BOOLEAN) TO authenticated;


-- ─────────────────────────────────────────────────────────────
-- 7. CUSTOMER EDIT ORDER — clean text
-- ─────────────────────────────────────────────────────────────
CREATE OR REPLACE FUNCTION grocery_customer_edit(p_order_id BIGINT, p_items JSONB, p_address TEXT, p_landmark TEXT,
  p_lat DOUBLE PRECISION DEFAULT NULL, p_lng DOUBLE PRECISION DEFAULT NULL, p_instructions TEXT DEFAULT NULL)
RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER AS $$
DECLARE
  v_order RECORD;
  v_item JSONB;
  v_product RECORD;
  v_qty INT;
  v_subtotal NUMERIC := 0;
  v_customer UUID := auth.uid();
  v_total NUMERIC;
BEGIN
  SELECT * INTO v_order FROM grocery_orders WHERE id = p_order_id AND customer_id = v_customer;
  IF v_order.id IS NULL THEN RAISE EXCEPTION 'ORDER_NOT_FOUND'; END IF;
  IF v_order.status > 'PENDING_STORE_APPROVAL' THEN
    RAISE EXCEPTION 'ORDER_LOCKED';
  END IF;
  IF p_items IS NULL OR jsonb_array_length(p_items) = 0 THEN RAISE EXCEPTION 'INVALID_ORDER'; END IF;

  DELETE FROM grocery_order_items WHERE order_id = p_order_id;
  FOR v_item IN SELECT * FROM jsonb_array_elements(p_items) LOOP
    v_qty := (v_item->>'qty')::int;
    IF v_qty IS NULL OR v_qty < 1 THEN CONTINUE; END IF;
    SELECT id, name, image_url, brand, unit, price, is_available, is_hidden
      INTO v_product FROM grocery_products WHERE id = (v_item->>'product_id')::bigint AND shop_id = v_order.store_id;
    IF v_product.id IS NULL OR v_product.is_available IS NOT TRUE OR v_product.is_hidden IS TRUE THEN CONTINUE; END IF;
    INSERT INTO grocery_order_items (order_id, product_id, product_name, product_image, brand, unit, price_at_order, qty, line_total, availability)
    VALUES (p_order_id, v_product.id, v_product.name, v_product.image_url, v_product.brand, v_product.unit, v_product.price, v_qty, v_product.price * v_qty, 'available');
    v_subtotal := v_subtotal + v_product.price * v_qty;
  END LOOP;
  IF v_subtotal = 0 THEN RAISE EXCEPTION 'NO_ORDERABLE_ITEMS'; END IF;

  v_total := v_subtotal + v_order.delivery_charge;
  UPDATE grocery_orders
    SET subtotal = v_subtotal, total = v_total,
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

  RETURN jsonb_build_object('order_id', p_order_id, 'subtotal', v_subtotal, 'total', v_total);
END $$;

GRANT EXECUTE ON FUNCTION grocery_customer_edit(BIGINT, JSONB, TEXT, TEXT, DOUBLE PRECISION, DOUBLE PRECISION, TEXT) TO authenticated;


-- ─────────────────────────────────────────────────────────────
-- 8. REVIEW ITEMS — clean text
-- ─────────────────────────────────────────────────────────────
CREATE OR REPLACE FUNCTION grocery_review_items(p_order_id BIGINT, p_items JSONB)
RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER AS $$
DECLARE
  v_order RECORD;
  v_item JSONB;
  v_oi RECORD;
  v_rep RECORD;
  v_any_unavailable BOOLEAN := false;
  v_available_count INT := 0;
  v_total_count INT := 0;
  v_role TEXT;
  v_customer UUID;
BEGIN
  SELECT * INTO v_order FROM grocery_orders WHERE id = p_order_id;
  IF v_order.id IS NULL THEN RAISE EXCEPTION 'ORDER_NOT_FOUND'; END IF;
  IF NOT EXISTS (
    SELECT 1 FROM grocery_shops
    WHERE id = v_order.store_id AND (
      store_owner_id = auth.uid()
      OR auth.jwt() ->> 'is_admin' = 'true'
      OR auth.jwt() ->> 'email' = '7398500509@onedistrict.app'
    )
  ) THEN RAISE EXCEPTION 'UNAUTHORIZED'; END IF;
  IF v_order.status NOT IN ('STORE_ACCEPTED', 'PREPARING') THEN
    RAISE EXCEPTION 'INVALID_STATUS: %', v_order.status;
  END IF;

  v_customer := v_order.customer_id;
  v_role := CASE WHEN auth.jwt() ->> 'is_admin' = 'true' OR auth.jwt() ->> 'email' = '7398500509@onedistrict.app' THEN 'admin' ELSE 'store' END;

  FOR v_item IN SELECT * FROM jsonb_array_elements(p_items) LOOP
    v_total_count := v_total_count + 1;
    v_oi := NULL;
    SELECT * INTO v_oi FROM grocery_order_items WHERE id = (v_item->>'item_id')::bigint AND order_id = p_order_id;
    IF v_oi.id IS NULL THEN CONTINUE; END IF;

    IF (v_item->>'available')::boolean = true THEN
      UPDATE grocery_order_items SET availability = 'available', is_customer_approved = true WHERE id = v_oi.id;
      v_available_count := v_available_count + 1;
    ELSE
      IF (v_item->>'replacement_product_id') IS NOT NULL THEN
        SELECT * INTO v_rep FROM grocery_products WHERE id = (v_item->>'replacement_product_id')::bigint AND shop_id = v_order.store_id;
        IF v_rep.id IS NOT NULL THEN
          UPDATE grocery_order_items SET
            availability = 'replacement_proposed',
            replacement_product_id = v_rep.id,
            replacement_price = v_rep.price,
            replacement_qty = COALESCE((v_item->>'replacement_qty')::int, v_oi.qty),
            is_customer_approved = false
          WHERE id = v_oi.id;
          v_any_unavailable := true;
        ELSE
          UPDATE grocery_order_items SET availability = 'unavailable', is_customer_approved = false WHERE id = v_oi.id;
          v_any_unavailable := true;
        END IF;
      ELSE
        UPDATE grocery_order_items SET availability = 'unavailable', is_customer_approved = false WHERE id = v_oi.id;
        v_any_unavailable := true;
      END IF;
    END IF;
  END LOOP;

  IF v_any_unavailable THEN
    UPDATE grocery_orders SET status = 'WAITING_FOR_CUSTOMER_CONFIRMATION', updated_at = now() WHERE id = p_order_id;
    PERFORM grocery_record_history(p_order_id, v_order.status, 'WAITING_FOR_CUSTOMER_CONFIRMATION', v_role, 'Order reviewed: some items unavailable', auth.uid());
    PERFORM grocery_notify('ITEM_UNAVAILABLE', v_customer, p_order_id,
      'Order updated - review required',
      'Your order has been reviewed. Some items are unavailable. Please review the updated order.');
    PERFORM grocery_notify('CUSTOMER_CONFIRMATION_REQUIRED', (SELECT store_owner_id FROM grocery_shops WHERE id = v_order.store_id), p_order_id,
      'Waiting for customer confirmation', 'Customer is reviewing the updated order.');
  ELSE
    PERFORM grocery_record_history(p_order_id, v_order.status, v_order.status, v_role, 'Order reviewed: all items available', auth.uid());
    PERFORM grocery_notify('ORDER_UPDATED', v_customer, p_order_id,
      'Order confirmed available', 'All items in your order are available.');
  END IF;

  RETURN jsonb_build_object('order_id', p_order_id, 'status', (SELECT status FROM grocery_orders WHERE id = p_order_id),
    'available_count', v_available_count, 'total_count', v_total_count);
END $$;

GRANT EXECUTE ON FUNCTION grocery_review_items(BIGINT, JSONB) TO authenticated;


-- ─────────────────────────────────────────────────────────────
-- 9. SUPPORT REQUEST — clean text
-- ─────────────────────────────────────────────────────────────
CREATE OR REPLACE FUNCTION grocery_support_request(p_order_id BIGINT, p_issue_type TEXT, p_message TEXT)
RETURNS BIGINT LANGUAGE plpgsql SECURITY DEFINER AS $$
DECLARE
  v_req_id BIGINT;
  v_order RECORD;
BEGIN
  SELECT * INTO v_order FROM grocery_orders WHERE id = p_order_id;
  IF v_order.id IS NULL THEN RAISE EXCEPTION 'ORDER_NOT_FOUND'; END IF;
  INSERT INTO grocery_support_requests (order_id, customer_id, issue_type, message)
  VALUES (p_order_id, auth.uid(), COALESCE(NULLIF(p_issue_type, ''), 'contact_support'), COALESCE(p_message, ''))
  RETURNING id INTO v_req_id;
  PERFORM grocery_notify('SUPPORT_REQUESTED', (SELECT store_owner_id FROM grocery_shops WHERE id = v_order.store_id), p_order_id,
    'Support requested', 'A customer needs help. Issue: ' || COALESCE(p_issue_type, 'General'));
  PERFORM grocery_notify('SUPPORT_REQUESTED', (SELECT id FROM auth.users WHERE email = '7398500509@onedistrict.app'), p_order_id,
    'Support requested', 'A customer needs help. Issue: ' || COALESCE(p_issue_type, 'General'));
  RETURN v_req_id;
END $$;

GRANT EXECUTE ON FUNCTION grocery_support_request(BIGINT, TEXT, TEXT) TO authenticated;
