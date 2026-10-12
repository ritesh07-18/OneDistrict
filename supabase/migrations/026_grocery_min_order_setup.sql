-- ════════════════════════════════════════════════════════════
-- MINIMUM ORDER VALUE
-- Adds a per-store minimum order value (₹) that the store owner or
-- admin can change any time. Enforced server-side at order place time.
-- ════════════════════════════════════════════════════════════

-- 1. Column on grocery_shops (0 = no minimum)
ALTER TABLE grocery_shops ADD COLUMN IF NOT EXISTS minimum_order_value NUMERIC(10,2) DEFAULT 0;

-- 2. admin_create_store overload that also accepts a minimum order value.
--    (Keeps the existing 5-arg and 11-arg overloads working.)
CREATE OR REPLACE FUNCTION public.admin_create_store(
  p_name text,
  p_location text DEFAULT ''::text,
  p_phone text DEFAULT ''::text,
  p_description text DEFAULT ''::text,
  p_image_url text DEFAULT ''::text,
  p_operating_status text DEFAULT 'open'::text,
  p_next_open_time text DEFAULT ''::text,
  p_delivery_available boolean DEFAULT true,
  p_delivery_info text DEFAULT ''::text,
  p_delivery_window text DEFAULT 'Same-day delivery'::text,
  p_service_radius_km numeric DEFAULT 5,
  p_minimum_order_value numeric DEFAULT 0
) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $function$
DECLARE
  v_id bigint;
BEGIN
  IF COALESCE(auth.jwt() ->> 'is_admin', 'false') <> 'true'
     AND COALESCE(auth.jwt() ->> 'email', '') <> '7398500509@onedistrict.app' THEN
    RAISE EXCEPTION 'UNAUTHORIZED';
  END IF;

  IF p_name IS NULL OR btrim(p_name) = '' THEN
    RAISE EXCEPTION 'NAME_REQUIRED';
  END IF;

  INSERT INTO grocery_shops (
    name, location, phone, description, image_url,
    operating_status, next_open_time, delivery_available,
    delivery_info, expected_delivery_window, service_radius_km,
    minimum_order_value
  )
  VALUES (
    btrim(p_name),
    COALESCE(NULLIF(p_location, ''), ''),
    COALESCE(NULLIF(p_phone, ''), ''),
    COALESCE(NULLIF(p_description, ''), ''),
    COALESCE(NULLIF(p_image_url, ''), ''),
    CASE WHEN p_operating_status IN ('open', 'closed') THEN p_operating_status ELSE 'open' END,
    COALESCE(NULLIF(p_next_open_time, ''), ''),
    COALESCE(p_delivery_available, true),
    COALESCE(NULLIF(p_delivery_info, ''), ''),
    COALESCE(NULLIF(p_delivery_window, ''), 'Same-day delivery'),
    COALESCE(NULLIF(p_service_radius_km, 0), 5),
    COALESCE(p_minimum_order_value, 0)
  )
  RETURNING id INTO v_id;

  RETURN jsonb_build_object('store_id', v_id, 'name', btrim(p_name));
END;
$function$;

GRANT EXECUTE ON FUNCTION public.admin_create_store(
  p_name text, p_location text, p_phone text, p_description text, p_image_url text,
  p_operating_status text, p_next_open_time text, p_delivery_available boolean,
  p_delivery_info text, p_delivery_window text, p_service_radius_km numeric,
  p_minimum_order_value numeric
) TO authenticated;

-- 3. Re-create grocery_place_order to reject carts below the store minimum.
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

  -- Minimum order value (store-level, 0 = no minimum)
  IF COALESCE(v_store.minimum_order_value, 0) > 0 AND v_subtotal < v_store.minimum_order_value THEN
    DELETE FROM grocery_orders WHERE id = v_order_id;
    RAISE EXCEPTION 'MINIMUM_ORDER_NOT_MET';
  END IF;

  IF v_subtotal >= v_free_threshold THEN v_delivery := 100; ELSE v_delivery := 50; END IF;
  v_total := v_subtotal + v_delivery;

  UPDATE grocery_orders
    SET order_no = 'OD-GROCERY-' || lpad(v_order_id::text, 5, '0'),
        subtotal = v_subtotal, delivery_charge = v_delivery, total = v_total,
        updated_at = now()
    WHERE id = v_order_id;

  PERFORM grocery_record_history(v_order_id, NULL, v_initial_status, 'customer', 'Order placed', v_customer);

  PERFORM grocery_notify('ORDER_RECEIVED', v_customer, v_order_id,
    'Order received',
    CASE WHEN v_is_online
      THEN 'Your order has been received. Please complete the payment to confirm it.'
      ELSE 'Your order has been received and is waiting for store confirmation.'
    END);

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