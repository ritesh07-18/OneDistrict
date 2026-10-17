-- ===========================================================================
-- 059_partner_first_delivery_flow.sql
--
-- FLIP THE GROCERY ORDER FLOW: DELIVERY PARTNER FIRST, STORE APPROVAL SECOND
--
-- Requested by the product owner:
--   "when an order is placed, delivery partners should start seeing it and get
--    an option to receive it, and AFTER THAT the store gets the option to
--    accept / reject."
--
-- New pipeline (COD shown; online paid orders keep 058's auto-accept):
--
--   Order placed (COD)
--     └─▶ PENDING_STORE_APPROVAL            (partner pool OPEN immediately)
--           ├─ partner "Accept delivery" ─▶ still PENDING_STORE_APPROVAL,
--           │    delivery_partner_id set    (store is told to approve)
--           └─ store accept ─▶ STORE_ACCEPTED   (assigned partner is kept)
--              store reject ─▶ STORE_REJECTED  (assigned partner is released)
--           ▲  if no partner claimed first, store accept still opens the pool
--              and notifies nearby partners exactly like before.
--
--   ──store mark_packed──▶ PACKED ──partner pickup──▶ OUT_FOR_DELIVERY ──▶ DELIVERED
--
-- Nothing is rewritten for the online flow: an online order only reaches
-- PENDING_STORE_APPROVAL after payment succeeds (all paid orders are
-- auto-accepted by the store in 058 and broadcast to partners at that point).
--
-- Idempotent + safe to re-run.
-- Apply: supabase db query --linked -f supabase/migrations/059_partner_first_delivery_flow.sql
-- ===========================================================================

-- ---------------------------------------------------------------------------
-- 1. grocery_place_order — COD orders now broadcast to nearby delivery
--    partners immediately (055 body, one line added in the non-online branch).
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
    -- Partner-first flow: let nearby online partners see / claim it right away,
    -- before the store has approved it.
    PERFORM public.grocery_notify_nearby_partners(v_order_id);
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

-- ---------------------------------------------------------------------------
-- 2. Available pool — open the pool the moment the order is placed
--    (053 body; PENDING_STORE_APPROVAL added to the state filter).
-- ---------------------------------------------------------------------------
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
  WHERE o.status IN ('PENDING_STORE_APPROVAL', 'STORE_ACCEPTED', 'PREPARING', 'PACKED')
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

GRANT EXECUTE ON FUNCTION public.delivery_available_orders() TO authenticated;

-- ---------------------------------------------------------------------------
-- 3. Self-accept — now also allowed on PENDING_STORE_APPROVAL. While the order
--    is still awaiting store approval the status is left untouched (only the
--    partner is assigned) so the store can still accept / reject it.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.delivery_accept_order(p_order_id bigint)
RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER AS $$
DECLARE
  v_partner public.delivery_partners;
  v_order public.grocery_orders;
  v_store public.grocery_shops;
  v_customer uuid;
  v_to text;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'LOGIN_REQUIRED'; END IF;
  SELECT * INTO v_partner FROM public.delivery_partners WHERE user_id = auth.uid();
  IF v_partner.id IS NULL THEN RAISE EXCEPTION 'PARTNER_NOT_FOUND'; END IF;
  IF v_partner.is_verified IS FALSE THEN RAISE EXCEPTION 'PARTNER_NOT_VERIFIED'; END IF;
  IF v_partner.availability = 'offline' THEN RAISE EXCEPTION 'PARTNER_OFFLINE'; END IF;

  SELECT * INTO v_order FROM public.grocery_orders WHERE id = p_order_id FOR UPDATE;
  IF v_order.id IS NULL THEN RAISE EXCEPTION 'ORDER_NOT_FOUND'; END IF;
  IF v_order.delivery_partner_id IS NOT NULL THEN RAISE EXCEPTION 'ALREADY_TAKEN'; END IF;
  IF v_order.status NOT IN ('PENDING_STORE_APPROVAL', 'STORE_ACCEPTED', 'PREPARING', 'PACKED') THEN
    RAISE EXCEPTION 'INVALID_STATE';
  END IF;

  v_to := CASE
    WHEN v_order.status = 'PACKED' THEN 'PACKED'
    WHEN v_order.status = 'PENDING_STORE_APPROVAL' THEN 'PENDING_STORE_APPROVAL'
    ELSE 'DELIVERY_CONFIRMED'
  END;

  UPDATE public.grocery_orders
    SET delivery_partner_id = v_partner.id,
        delivery_assignment_type = 'self',
        delivery_assigned_at = now(),
        status = v_to,
        updated_at = now()
    WHERE id = p_order_id;

  UPDATE public.delivery_partners SET availability = 'busy', updated_at = now()
    WHERE id = v_partner.id;

  PERFORM public.grocery_record_history(p_order_id, v_order.status, v_to, 'delivery',
    'Delivery partner ' || v_partner.full_name || ' accepted the order', auth.uid());

  SELECT * INTO v_store FROM public.grocery_shops WHERE id = v_order.store_id;
  v_customer := v_order.customer_id;

  IF v_order.status = 'PENDING_STORE_APPROVAL' THEN
    -- Partner-first: the store has not approved yet, so ask it to.
    PERFORM public.grocery_notify('DELIVERY_ASSIGNED', v_store.store_owner_id, p_order_id,
      'Delivery partner ready',
      v_partner.full_name || ' wants to deliver order ' || COALESCE(v_order.order_no, '') || '. Please accept the order.');
    PERFORM public.grocery_notify('DELIVERY_ASSIGNED', v_customer, p_order_id,
      'Delivery partner assigned',
      'A delivery partner will handle your order once the store confirms it.');
  ELSE
    PERFORM public.grocery_notify('DELIVERY_ASSIGNED', v_store.store_owner_id, p_order_id,
      'Delivery partner assigned',
      v_partner.full_name || ' will deliver order ' || COALESCE(v_order.order_no, '') || '.');
    PERFORM public.grocery_notify('DELIVERY_ASSIGNED', v_customer, p_order_id,
      'Order confirmed',
      'A delivery partner has been assigned to your order.');
  END IF;

  RETURN jsonb_build_object('order_id', p_order_id, 'status', v_to,
    'partner_id', v_partner.id, 'assignment_type', 'self');
END $$;

GRANT EXECUTE ON FUNCTION public.delivery_accept_order(bigint) TO authenticated;

-- ---------------------------------------------------------------------------
-- 4. Release offer — also allowed while awaiting store approval
--    (056 body; PENDING_STORE_APPROVAL added to the allowed states).
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.delivery_reject_offer(p_order_id bigint)
RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER AS $$
DECLARE
  v_order public.grocery_orders;
  v_partner public.delivery_partners;
  v_store public.grocery_shops;
  v_to text;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'LOGIN_REQUIRED'; END IF;

  SELECT * INTO v_order FROM public.grocery_orders WHERE id = p_order_id FOR UPDATE;
  IF v_order.id IS NULL THEN RAISE EXCEPTION 'ORDER_NOT_FOUND'; END IF;
  IF v_order.delivery_partner_id IS NULL THEN RAISE EXCEPTION 'NOT_ASSIGNED'; END IF;

  SELECT * INTO v_partner FROM public.delivery_partners WHERE id = v_order.delivery_partner_id;
  IF v_partner.user_id <> auth.uid() AND NOT public.delivery_is_staff(p_order_id) THEN
    RAISE EXCEPTION 'UNAUTHORIZED';
  END IF;
  IF v_order.status NOT IN ('PENDING_STORE_APPROVAL', 'DELIVERY_CONFIRMED', 'PACKED', 'STORE_ACCEPTED', 'PREPARING') THEN
    RAISE EXCEPTION 'INVALID_STATE';
  END IF;

  v_to := CASE WHEN v_order.status = 'DELIVERY_CONFIRMED' THEN 'STORE_ACCEPTED' ELSE v_order.status END;

  UPDATE public.grocery_orders
    SET delivery_partner_id = NULL,
        delivery_assignment_type = NULL,
        delivery_assigned_at = NULL,
        status = v_to,
        updated_at = now()
    WHERE id = p_order_id;

  UPDATE public.delivery_partners SET availability = 'online', updated_at = now()
    WHERE id = v_partner.id AND availability = 'busy';

  PERFORM public.grocery_record_history(p_order_id, v_order.status, v_to, 'delivery',
    'Delivery assignment released', auth.uid());

  SELECT * INTO v_store FROM public.grocery_shops WHERE id = v_order.store_id;
  PERFORM public.grocery_notify('DELIVERY_UNASSIGNED', v_store.store_owner_id, p_order_id,
    'Delivery released',
    'Order ' || COALESCE(v_order.order_no, '') || ' is back in the available pool.');
  -- It is up for grabs again — tell nearby online partners.
  PERFORM public.grocery_notify_nearby_partners(p_order_id);

  RETURN jsonb_build_object('order_id', p_order_id, 'status', v_to);
END $$;

GRANT EXECUTE ON FUNCTION public.delivery_reject_offer(bigint) TO authenticated;

-- ---------------------------------------------------------------------------
-- 5. Partner job list — an assigned order stays visible to the partner through
--    PENDING_STORE_APPROVAL (waiting for the store) and STORE_ACCEPTED
--    (approved, waiting to be packed).
--    (053 body; active states extended.)
-- ---------------------------------------------------------------------------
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
      WHEN p_state = 'active'  THEN o.status IN ('PENDING_STORE_APPROVAL', 'STORE_ACCEPTED', 'DELIVERY_CONFIRMED', 'PACKED', 'OUT_FOR_DELIVERY')
      ELSE TRUE
    END
  ORDER BY o.created_at DESC
  LIMIT 100;
END $$;

GRANT EXECUTE ON FUNCTION public.delivery_my_jobs(text) TO authenticated;

-- ---------------------------------------------------------------------------
-- 6. Store state machine — if a delivery partner already claimed the order,
--    keep/confirm them on accept, and release them on reject. Never ping other
--    partners when someone is already assigned.
--    (056 body; accept / reject branches updated.)
-- ---------------------------------------------------------------------------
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
  v_dname TEXT;
  v_dphone TEXT;
  v_partner_user UUID;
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

  IF v_order.delivery_partner_id IS NOT NULL THEN
    SELECT user_id INTO v_partner_user FROM delivery_partners WHERE id = v_order.delivery_partner_id;
  END IF;

  CASE p_action
    WHEN 'accept' THEN
      IF v_from <> 'PENDING_STORE_APPROVAL' THEN RAISE EXCEPTION 'INVALID_TRANSITION'; END IF;
      v_to := 'STORE_ACCEPTED';
      PERFORM grocery_record_history(p_order_id, v_from, v_to, v_role, CASE WHEN v_note = '' THEN 'Order accepted by store' ELSE v_note END, auth.uid());
      IF v_order.delivery_partner_id IS NOT NULL THEN
        -- A delivery partner claimed this order before store approval.
        PERFORM grocery_notify('ORDER_ACCEPTED', v_partner_user, p_order_id,
          'Delivery approved by store',
          'The store approved order ' || COALESCE(v_order.order_no, '') || '. Get ready for pickup.');
        PERFORM grocery_notify('ORDER_ACCEPTED', v_customer, p_order_id, 'Order accepted',
          'Your order has been accepted by the store and a delivery partner is assigned.');
      ELSE
        PERFORM grocery_notify('ORDER_ACCEPTED', v_customer, p_order_id, 'Order accepted',
          'Your order has been accepted by the store. We are looking for a delivery partner.');
        -- Broadcast to nearby online partners: the search starts here.
        PERFORM public.grocery_notify_nearby_partners(p_order_id);
      END IF;
    WHEN 'reject' THEN
      IF v_from <> 'PENDING_STORE_APPROVAL' THEN RAISE EXCEPTION 'INVALID_TRANSITION'; END IF;
      v_to := 'STORE_REJECTED';
      IF v_order.delivery_partner_id IS NOT NULL THEN
        -- Release the partner who had claimed this order.
        PERFORM grocery_notify('ORDER_REJECTED', v_partner_user, p_order_id,
          'Order rejected by store',
          'The store rejected order ' || COALESCE(v_order.order_no, '') || '. You have been released.');
        UPDATE public.delivery_partners SET availability = 'online', updated_at = now()
          WHERE id = v_order.delivery_partner_id AND availability = 'busy';
        UPDATE public.grocery_orders
          SET delivery_partner_id = NULL, delivery_assignment_type = NULL,
              delivery_assigned_at = NULL
          WHERE id = p_order_id;
      END IF;
      PERFORM grocery_record_history(p_order_id, v_from, v_to, v_role, CASE WHEN v_note = '' THEN 'Order rejected by store' ELSE v_note END, auth.uid());
      PERFORM grocery_notify('ORDER_REJECTED', v_customer, p_order_id, 'Order rejected', 'Your order was rejected by the store.');
    WHEN 'start_preparing' THEN
      -- Legacy action; not surfaced in the UI anymore.
      IF v_from <> 'STORE_ACCEPTED' THEN RAISE EXCEPTION 'INVALID_TRANSITION'; END IF;
      v_to := 'PREPARING';
      PERFORM grocery_record_history(p_order_id, v_from, v_to, v_role, CASE WHEN v_note = '' THEN 'Preparation started' ELSE v_note END, auth.uid());
      PERFORM grocery_notify('ORDER_PREPARING', v_customer, p_order_id, 'Preparing', 'Your order is being prepared.');
    WHEN 'mark_packed' THEN
      -- Packing may follow acceptance directly, or a partner confirming first.
      IF v_from NOT IN ('STORE_ACCEPTED', 'PREPARING', 'DELIVERY_CONFIRMED') THEN RAISE EXCEPTION 'INVALID_TRANSITION'; END IF;
      v_to := 'PACKED';
      PERFORM grocery_record_history(p_order_id, v_from, v_to, v_role, CASE WHEN v_note = '' THEN 'Order packed' ELSE v_note END, auth.uid());
      PERFORM grocery_notify('ORDER_PACKED', v_customer, p_order_id, 'Order packed', 'Your order has been packed.');
    WHEN 'out_for_delivery' THEN
      IF v_from <> 'PACKED' THEN RAISE EXCEPTION 'INVALID_TRANSITION'; END IF;
      v_to := 'OUT_FOR_DELIVERY';
      v_dname := COALESCE(p_delivery_name, '');
      v_dphone := COALESCE(p_delivery_phone, '');
      IF v_order.delivery_partner_id IS NOT NULL THEN
        SELECT COALESCE(full_name, ''), COALESCE(phone, '')
          INTO v_dname, v_dphone
          FROM delivery_partners WHERE id = v_order.delivery_partner_id;
      END IF;
      INSERT INTO grocery_delivery_details (order_id, delivery_person_name, delivery_person_phone, dispatched_at)
      VALUES (p_order_id, v_dname, v_dphone, now())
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
      IF v_from NOT IN ('OUT_FOR_DELIVERY', 'PACKED', 'DELIVERY_CONFIRMED') THEN RAISE EXCEPTION 'INVALID_TRANSITION'; END IF;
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

-- ---------------------------------------------------------------------------
-- 7. Expose the assigned delivery partner on the order view so the store owner
--    (and the customer) can see who claimed the order.
--    (054 body; three columns appended at the end.)
-- ---------------------------------------------------------------------------
CREATE OR REPLACE VIEW public.v_grocery_orders
WITH (security_invoker = true) AS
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
       dd.delivered_at,
       o.tax_total,
       o.cgst_total,
       o.sgst_total,
       o.discount_total,
       o.paid_amount,
       o.refund_amount,
       o.refund_status,
       o.refund_id,
       o.refunded_at,
       o.delivery_partner_id,
       dp.full_name AS delivery_partner_name,
       dp.phone AS delivery_partner_phone
FROM public.grocery_orders o
JOIN public.grocery_shops st ON st.id = o.store_id
LEFT JOIN LATERAL (
  SELECT COALESCE(p.name, ''::text) AS user_metadata_name
  FROM public.profiles p
  WHERE p.id = o.customer_id
) u ON true
LEFT JOIN public.grocery_delivery_details dd ON dd.order_id = o.id
LEFT JOIN public.delivery_partners dp ON dp.id = o.delivery_partner_id;

REVOKE ALL ON public.v_grocery_orders FROM anon, authenticated;
GRANT SELECT ON public.v_grocery_orders TO anon, authenticated;

DO $$ BEGIN
  RAISE NOTICE '059: partner-first delivery flow ready (partner claims, then store approves).';
END $$;
