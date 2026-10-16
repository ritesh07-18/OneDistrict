-- ============================================================
-- 056 — Delivery flow notifications
--
-- Closes the notification gaps in the search-partner-first flow (053):
--
--   1. NEW: grocery_notify_nearby_partners(order) — tells every verified,
--      online delivery partner within the store's service radius that a new
--      order is available. Called the moment an order enters the partner
--      pool (store accepts → STORE_ACCEPTED), so the system "starts finding
--      delivery partners nearby" automatically.
--   2. When a released assignment returns to the pool, nearby partners are
--      told again.
--   3. delivery_complete now notifies the assigned PARTNER and the admin too
--      (customer + store were already notified) — everyone learns the order
--      was delivered.
--   4. delivery_fail now notifies the assigned PARTNER and the admin too.
--
-- No state-machine / status changes. Idempotent + safe to re-run.
-- Apply: supabase db query --linked -f supabase/migrations/056_delivery_flow_notifications.sql
-- ============================================================

-- ---------------------------------------------------------------------------
-- 1. Notify nearby online partners that an order is up for grabs
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.grocery_notify_nearby_partners(p_order_id bigint)
RETURNS int
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $fn$
DECLARE
  v_order RECORD;
  v_store RECORD;
  v_radius numeric;
  v_partner_user uuid;
  v_count int := 0;
BEGIN
  SELECT * INTO v_order FROM public.grocery_orders WHERE id = p_order_id;
  IF v_order.id IS NULL THEN RETURN 0; END IF;

  SELECT * INTO v_store FROM public.grocery_shops WHERE id = v_order.store_id;
  IF v_store.id IS NULL THEN RETURN 0; END IF;

  v_radius := COALESCE(
    NULLIF(v_store.service_radius_km, 0),
    COALESCE((SELECT value::numeric FROM public.grocery_config WHERE key = 'service_radius_km'), 5));

  FOR v_partner_user IN
    SELECT dp.user_id
    FROM public.delivery_partners dp
    WHERE dp.is_verified IS TRUE
      AND dp.is_active IS TRUE
      AND dp.availability = 'online'
      AND dp.id IS DISTINCT FROM v_order.delivery_partner_id
      AND (
        dp.current_lat IS NULL
        OR v_store.latitude IS NULL OR v_store.longitude IS NULL
        OR public.geo_distance_km(dp.current_lat, dp.current_lng, v_store.latitude, v_store.longitude) <= v_radius
      )
  LOOP
    PERFORM public.grocery_notify(
      'NEW_DELIVERY_OFFER',
      v_partner_user,
      p_order_id,
      'New delivery available nearby',
      'A new grocery order is available near you. Open the app to accept it.');
    v_count := v_count + 1;
  END LOOP;

  RETURN v_count;
END $fn$;

GRANT EXECUTE ON FUNCTION public.grocery_notify_nearby_partners(bigint) TO authenticated;

-- ---------------------------------------------------------------------------
-- 2. grocery_advance_status_core (053 body) + notify nearby partners on
--    the transition into STORE_ACCEPTED, where the pool opens.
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
      PERFORM grocery_notify('ORDER_ACCEPTED', v_customer, p_order_id, 'Order accepted',
        'Your order has been accepted by the store. We are looking for a delivery partner.');
      -- Broadcast to nearby online partners: the search starts here.
      PERFORM public.grocery_notify_nearby_partners(p_order_id);
    WHEN 'reject' THEN
      IF v_from <> 'PENDING_STORE_APPROVAL' THEN RAISE EXCEPTION 'INVALID_TRANSITION'; END IF;
      v_to := 'STORE_REJECTED';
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
-- 3. delivery_complete (053) + notify the partner and the admin too
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.delivery_complete(p_order_id bigint, p_note text DEFAULT '')
RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER AS $$
DECLARE
  v_order public.grocery_orders;
  v_store public.grocery_shops;
  v_partner_user uuid;
BEGIN
  v_order := public.delivery_assert_assigned(p_order_id);
  IF v_order.status NOT IN ('OUT_FOR_DELIVERY', 'PACKED', 'DELIVERY_CONFIRMED') THEN RAISE EXCEPTION 'INVALID_STATE'; END IF;
  SELECT * INTO v_store FROM public.grocery_shops WHERE id = v_order.store_id;

  INSERT INTO public.grocery_delivery_details (order_id, delivered_at)
  VALUES (p_order_id, now())
  ON CONFLICT (order_id) DO UPDATE SET delivered_at = now(), failed_at = NULL, failure_reason = '';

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

  IF v_order.delivery_partner_id IS NOT NULL THEN
    SELECT user_id INTO v_partner_user FROM public.delivery_partners WHERE id = v_order.delivery_partner_id;
    PERFORM public.grocery_notify('ORDER_DELIVERED', v_partner_user, p_order_id,
      'Delivery completed', 'You delivered order ' || COALESCE(v_order.order_no, '') || '. Great job!');
  END IF;
  PERFORM public.grocery_notify('ORDER_DELIVERED', (SELECT id FROM auth.users WHERE email = '7398500509@onedistrict.app'), p_order_id,
    'Delivered', 'Order ' || COALESCE(v_order.order_no, '') || ' was delivered.');

  RETURN jsonb_build_object('order_id', p_order_id, 'status', 'DELIVERED');
END $$;

GRANT EXECUTE ON FUNCTION public.delivery_complete(bigint, text) TO authenticated;

-- ---------------------------------------------------------------------------
-- 4. delivery_fail (053) + notify the partner and the admin too
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.delivery_fail(p_order_id bigint, p_reason text DEFAULT '')
RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER AS $$
DECLARE
  v_order public.grocery_orders;
  v_store public.grocery_shops;
  v_partner_user uuid;
  v_reason text := COALESCE(NULLIF(p_reason, ''), 'Delivery failed');
BEGIN
  v_order := public.delivery_assert_assigned(p_order_id);
  IF v_order.status NOT IN ('OUT_FOR_DELIVERY', 'PACKED', 'DELIVERY_CONFIRMED') THEN RAISE EXCEPTION 'INVALID_STATE'; END IF;
  SELECT * INTO v_store FROM public.grocery_shops WHERE id = v_order.store_id;

  INSERT INTO public.grocery_delivery_details (order_id, failed_at, failure_reason)
  VALUES (p_order_id, now(), v_reason)
  ON CONFLICT (order_id) DO UPDATE SET failed_at = now(), failure_reason = v_reason;

  UPDATE public.grocery_orders SET status = 'DELIVERY_FAILED', updated_at = now()
    WHERE id = p_order_id;

  UPDATE public.delivery_partners SET availability = 'online', updated_at = now()
    WHERE id = v_order.delivery_partner_id;

  PERFORM public.grocery_record_history(p_order_id, v_order.status, 'DELIVERY_FAILED', 'delivery',
    v_reason, auth.uid());

  PERFORM public.grocery_notify('DELIVERY_FAILED', v_order.customer_id, p_order_id,
    'Delivery failed', 'Your order could not be delivered.');
  PERFORM public.grocery_notify('DELIVERY_FAILED', v_store.store_owner_id, p_order_id,
    'Delivery failed', 'Order ' || COALESCE(v_order.order_no, '') || ' failed: ' || v_reason);

  IF v_order.delivery_partner_id IS NOT NULL THEN
    SELECT user_id INTO v_partner_user FROM public.delivery_partners WHERE id = v_order.delivery_partner_id;
    PERFORM public.grocery_notify('DELIVERY_FAILED', v_partner_user, p_order_id,
      'Delivery failed', 'Order ' || COALESCE(v_order.order_no, '') || ' was marked failed: ' || v_reason);
  END IF;
  PERFORM public.grocery_notify('DELIVERY_FAILED', (SELECT id FROM auth.users WHERE email = '7398500509@onedistrict.app'), p_order_id,
    'Delivery failed', 'Order ' || COALESCE(v_order.order_no, '') || ' failed: ' || v_reason);

  RETURN jsonb_build_object('order_id', p_order_id, 'status', 'DELIVERY_FAILED');
END $$;

GRANT EXECUTE ON FUNCTION public.delivery_fail(bigint, text) TO authenticated;

-- ---------------------------------------------------------------------------
-- 5. delivery_reject_offer (053) + re-broadcast to nearby partners when the
--    order returns to the pool.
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
  IF v_order.status NOT IN ('DELIVERY_CONFIRMED', 'PACKED', 'STORE_ACCEPTED', 'PREPARING') THEN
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
