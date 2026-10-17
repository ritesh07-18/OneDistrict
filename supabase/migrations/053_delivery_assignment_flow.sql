-- ============================================================
-- DELIVERY ASSIGNMENT FLOW (search-partner-first)
--
-- New grocery order pipeline (supersedes 042's PACKED-first assignment):
--
--   PENDING_STORE_APPROVAL ──store accept──▶ STORE_ACCEPTED   ("Looking for delivery partner")
--       └─ partner pool is open here ──partner accept──▶ DELIVERY_CONFIRMED ("Order confirmed")
--   ──store mark_packed──▶ PACKED ("Delivery is packed")
--   ──partner pickup (delivery_start) or store out_for_delivery──▶ OUT_FOR_DELIVERY
--   ──▶ DELIVERED
--
-- PREPARING is kept only for backward compatibility (legacy rows / an order
-- that transitioned before this migration). It is no longer offered in the UI.
--
-- Assignment may happen either before the order is packed (STORE_ACCEPTED →
-- DELIVERY_CONFIRMED) or after (PACKED stays PACKED once a partner takes it).
--
-- NOTE: this migration re-creates `delivery_available_orders` and
-- `delivery_my_jobs`, keeping the payout columns added by
-- 050_delivery_partner_payout_tiers.sql (partner_payout / payout_distance_km).
-- The return row type is unchanged, so CREATE OR REPLACE is valid.
--
-- Idempotent + safe to re-run. Apply:
--   supabase db query --linked -f supabase/migrations/053_delivery_assignment_flow.sql
-- ============================================================

-- ---------------------------------------------------------------------------
-- 1. Order state machine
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
-- 2. Available pool — expose accepted/preparing/packed unassigned orders
--    (return row type preserved from 049: ends with partner_payout)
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
  WHERE o.status IN ('STORE_ACCEPTED', 'PREPARING', 'PACKED')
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
-- 3. Self-accept — assign and move to DELIVERY_CONFIRMED (unless already packed)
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
  IF v_order.status NOT IN ('STORE_ACCEPTED', 'PREPARING', 'PACKED') THEN RAISE EXCEPTION 'INVALID_STATE'; END IF;

  v_to := CASE WHEN v_order.status = 'PACKED' THEN 'PACKED' ELSE 'DELIVERY_CONFIRMED' END;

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
  PERFORM public.grocery_notify('DELIVERY_ASSIGNED', v_store.store_owner_id, p_order_id,
    'Delivery partner assigned',
    v_partner.full_name || ' will deliver order ' || COALESCE(v_order.order_no, '') || '.');
  PERFORM public.grocery_notify('DELIVERY_ASSIGNED', v_customer, p_order_id,
    'Order confirmed',
    'A delivery partner has been assigned to your order.');

  RETURN jsonb_build_object('order_id', p_order_id, 'status', v_to,
    'partner_id', v_partner.id, 'assignment_type', 'self');
END $$;

GRANT EXECUTE ON FUNCTION public.delivery_accept_order(bigint) TO authenticated;

-- ---------------------------------------------------------------------------
-- 4. Direct assign (store/admin) — same target state rule
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.delivery_assign_order(p_order_id bigint, p_partner_id bigint)
RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER AS $$
DECLARE
  v_partner public.delivery_partners;
  v_order public.grocery_orders;
  v_store public.grocery_shops;
  v_to text;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'LOGIN_REQUIRED'; END IF;
  IF NOT public.delivery_is_staff(p_order_id) THEN RAISE EXCEPTION 'UNAUTHORIZED'; END IF;

  SELECT * INTO v_partner FROM public.delivery_partners WHERE id = p_partner_id;
  IF v_partner.id IS NULL THEN RAISE EXCEPTION 'PARTNER_NOT_FOUND'; END IF;

  SELECT * INTO v_order FROM public.grocery_orders WHERE id = p_order_id FOR UPDATE;
  IF v_order.id IS NULL THEN RAISE EXCEPTION 'ORDER_NOT_FOUND'; END IF;
  IF v_order.status NOT IN ('STORE_ACCEPTED', 'PREPARING', 'PACKED') THEN RAISE EXCEPTION 'INVALID_STATE'; END IF;
  IF v_order.delivery_partner_id IS NOT NULL THEN RAISE EXCEPTION 'ALREADY_TAKEN'; END IF;

  v_to := CASE WHEN v_order.status = 'PACKED' THEN 'PACKED' ELSE 'DELIVERY_CONFIRMED' END;

  UPDATE public.grocery_orders
    SET delivery_partner_id = v_partner.id,
        delivery_assignment_type = 'assigned',
        delivery_assigned_at = now(),
        status = v_to,
        updated_at = now()
    WHERE id = p_order_id;

  UPDATE public.delivery_partners SET availability = 'busy', updated_at = now()
    WHERE id = v_partner.id;

  PERFORM public.grocery_record_history(p_order_id, v_order.status, v_to, 'store',
    'Order assigned to delivery partner ' || v_partner.full_name, auth.uid());

  SELECT * INTO v_store FROM public.grocery_shops WHERE id = v_order.store_id;
  PERFORM public.grocery_notify('DELIVERY_ASSIGNED', v_partner.user_id, p_order_id,
    'New delivery assigned',
    'You have been assigned order ' || COALESCE(v_order.order_no, '') || '.');
  PERFORM public.grocery_notify('DELIVERY_ASSIGNED', v_order.customer_id, p_order_id,
    'Order confirmed',
    'A delivery partner has been assigned to your order.');

  RETURN jsonb_build_object('order_id', p_order_id, 'status', v_to,
    'partner_id', v_partner.id, 'assignment_type', 'assigned');
END $$;

GRANT EXECUTE ON FUNCTION public.delivery_assign_order(bigint, bigint) TO authenticated;

-- ---------------------------------------------------------------------------
-- 5. Release offer — revert to STORE_ACCEPTED when it was only confirmed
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

  RETURN jsonb_build_object('order_id', p_order_id, 'status', v_to);
END $$;

GRANT EXECUTE ON FUNCTION public.delivery_reject_offer(bigint) TO authenticated;

-- ---------------------------------------------------------------------------
-- 6. Pickup — partner starts delivery (order must be packed)
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.delivery_start(p_order_id bigint)
RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER AS $$
DECLARE
  v_order public.grocery_orders;
  v_partner public.delivery_partners;
  v_store public.grocery_shops;
BEGIN
  v_order := public.delivery_assert_assigned(p_order_id);
  IF v_order.status <> 'PACKED' THEN RAISE EXCEPTION 'INVALID_STATE'; END IF;
  SELECT * INTO v_partner FROM public.delivery_partners WHERE id = v_order.delivery_partner_id;
  SELECT * INTO v_store FROM public.grocery_shops WHERE id = v_order.store_id;

  INSERT INTO public.grocery_delivery_details
    (order_id, delivery_person_name, delivery_person_phone, dispatched_at)
  VALUES (p_order_id, v_partner.full_name, v_partner.phone, now())
  ON CONFLICT (order_id) DO UPDATE SET
    delivery_person_name = EXCLUDED.delivery_person_name,
    delivery_person_phone = EXCLUDED.delivery_person_phone,
    dispatched_at = now(), failed_at = NULL, failure_reason = '', delivered_at = NULL;

  UPDATE public.grocery_orders SET status = 'OUT_FOR_DELIVERY', updated_at = now()
    WHERE id = p_order_id;

  PERFORM public.grocery_record_history(p_order_id, 'PACKED', 'OUT_FOR_DELIVERY', 'delivery',
    'Picked up for delivery by ' || v_partner.full_name, auth.uid());

  PERFORM public.grocery_notify('ORDER_OUT_FOR_DELIVERY', v_order.customer_id, p_order_id,
    'Out for delivery', 'Your order is out for delivery.');
  PERFORM public.grocery_notify('ORDER_OUT_FOR_DELIVERY', v_store.store_owner_id, p_order_id,
    'Out for delivery', 'Order ' || COALESCE(v_order.order_no, '') || ' is out for delivery.');

  RETURN jsonb_build_object('order_id', p_order_id, 'status', 'OUT_FOR_DELIVERY');
END $$;

GRANT EXECUTE ON FUNCTION public.delivery_start(bigint) TO authenticated;

-- ---------------------------------------------------------------------------
-- 7. Complete / fail — also allow DELIVERY_CONFIRMED (packed step skipped)
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.delivery_complete(p_order_id bigint, p_note text DEFAULT '')
RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER AS $$
DECLARE
  v_order public.grocery_orders;
  v_store public.grocery_shops;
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

  RETURN jsonb_build_object('order_id', p_order_id, 'status', 'DELIVERED');
END $$;

GRANT EXECUTE ON FUNCTION public.delivery_complete(bigint, text) TO authenticated;

CREATE OR REPLACE FUNCTION public.delivery_fail(p_order_id bigint, p_reason text DEFAULT '')
RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER AS $$
DECLARE
  v_order public.grocery_orders;
  v_store public.grocery_shops;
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

  RETURN jsonb_build_object('order_id', p_order_id, 'status', 'DELIVERY_FAILED');
END $$;

GRANT EXECUTE ON FUNCTION public.delivery_fail(bigint, text) TO authenticated;

-- ---------------------------------------------------------------------------
-- 8. Partner job list — DELIVERY_CONFIRMED counts as active
--    (return row type preserved from 049: partner_payout + payout_distance_km)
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
      WHEN p_state = 'active'  THEN o.status IN ('DELIVERY_CONFIRMED', 'PACKED', 'OUT_FOR_DELIVERY')
      ELSE TRUE
    END
  ORDER BY o.created_at DESC
  LIMIT 100;
END $$;

GRANT EXECUTE ON FUNCTION public.delivery_my_jobs(text) TO authenticated;
