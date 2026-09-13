-- ============================================================
-- GROCERY ORDER PUSH NOTIFICATIONS  (order status -> user + store)
-- Run in Supabase SQL Editor. Safe to re-run.
--
-- Makes EVERY order step (placed → accepted/approved → preparing →
-- packed → out for delivery → delivered, plus rejected/cancelled/
-- failed/delayed) notify BOTH sides — the customer who ordered AND
-- the store that received it — with:
--   1. An in-app row in `notifications` (shown live via realtime).
--   2. A real FCM push to every device of that user, fired from the
--      `order-push-notify` edge function.
--
-- Prerequisites:
--   1. Deploy the edge function first:
--        supabase functions deploy order-push-notify --no-verify-jwt
--      and set FCM_SERVICE_ACCOUNT env var on that function.
--   2. pg_net must be available (default on Paid/Teams; on free tier
--      enable it in the dashboard). If missing, in-app notifications
--      still work — only real push is skipped.
-- ============================================================

-- Enable pg_net for outbound HTTP from Postgres (no-op if not available).
CREATE EXTENSION IF NOT EXISTS pg_net;

-- Where grocery_push POSTs. Override via UPDATE if you deploy elsewhere.
INSERT INTO grocery_config (key, value)
VALUES ('push_function_url', 'https://ickujephaolrspezvpoi.supabase.co/functions/v1/order-push-notify')
ON CONFLICT (key) DO NOTHING;

-- Internal: fire an FCM push to ONE recipient for an order event
-- (no-op if pg_net or the function URL is unavailable).
CREATE OR REPLACE FUNCTION grocery_push(
  p_recipient UUID,
  p_order_id BIGINT,
  p_title TEXT,
  p_body TEXT,
  p_type TEXT
) RETURNS VOID LANGUAGE plpgsql AS $$
DECLARE
  v_url TEXT;
  v_has_pg_net BOOLEAN;
BEGIN
  IF p_recipient IS NULL THEN RETURN; END IF;
  SELECT
    to_regprocedure('net.http_post(text,jsonb,jsonb)') IS NOT NULL
    OR to_regprocedure('net.http_post(text,jsonb,jsonb,integer)') IS NOT NULL
  INTO v_has_pg_net;
  IF NOT v_has_pg_net THEN RETURN; END IF;
  SELECT COALESCE((SELECT value FROM grocery_config WHERE key = 'push_function_url'), '')
  INTO v_url;
  IF v_url = '' THEN RETURN; END IF;
  PERFORM net.http_post(
    url := v_url,
    headers := jsonb_build_object('Content-Type', 'application/json'),
    body := jsonb_build_object(
      'user_id', p_recipient::text,
      'title', p_title,
      'body', p_body,
      'data', jsonb_build_object('order_id', p_order_id, 'type', p_type)
    )
  );
END $$;

-- Internal: create in-app notification AND send the FCM push.
-- Every grocery event (placed/approved/preparing/packed/out-for-delivery/
-- delivered/... ) already flows through this, so adding the push here wires
-- the entire order funnel to real push in one place.
CREATE OR REPLACE FUNCTION grocery_notify(
  p_type TEXT,
  p_recipient UUID,
  p_order_id BIGINT,
  p_title TEXT,
  p_body TEXT
) RETURNS VOID LANGUAGE plpgsql AS $$
BEGIN
  IF p_recipient IS NULL THEN RETURN; END IF;
  INSERT INTO notifications (title, body, notification_type, recipient_user_id, order_id)
  VALUES (p_title, p_body, p_type, p_recipient, p_order_id);
  PERFORM grocery_push(p_recipient, p_order_id, p_title, p_body, p_type);
END $$;

-- ============================================================
-- STORE-SIDE VISIBILITY ON EVERY MILESTONE
-- grocery_advance_status already notifies the CUSTOMER at each step.
-- This adds the same notifications to the STORE owner (and admin), so BOTH
-- parties see + get pushed every step.
-- ============================================================

CREATE OR REPLACE FUNCTION grocery_advance_status(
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

  -- State machine
  CASE p_action
    WHEN 'accept' THEN
      IF v_from <> 'PENDING_STORE_APPROVAL' THEN RAISE EXCEPTION 'INVALID_TRANSITION'; END IF;
      v_to := 'STORE_ACCEPTED';
      PERFORM grocery_record_history(p_order_id, v_from, v_to, v_role, CASE WHEN v_note = '' THEN 'Order accepted by store' ELSE v_note END, auth.uid());
      PERFORM grocery_notify('ORDER_ACCEPTED', v_customer, p_order_id, 'Order accepted', 'Your grocery order #' || p_order_id || ' has been accepted by the store.');
    WHEN 'reject' THEN
      IF v_from <> 'PENDING_STORE_APPROVAL' THEN RAISE EXCEPTION 'INVALID_TRANSITION'; END IF;
      v_to := 'STORE_REJECTED';
      PERFORM grocery_record_history(p_order_id, v_from, v_to, v_role, CASE WHEN v_note = '' THEN 'Order rejected by store' ELSE v_note END, auth.uid());
      PERFORM grocery_notify('ORDER_REJECTED', v_customer, p_order_id, 'Order rejected', 'Your grocery order #' || p_order_id || ' was rejected by the store.');
    WHEN 'start_preparing' THEN
      IF v_from <> 'STORE_ACCEPTED' THEN RAISE EXCEPTION 'INVALID_TRANSITION'; END IF;
      v_to := 'PREPARING';
      PERFORM grocery_record_history(p_order_id, v_from, v_to, v_role, CASE WHEN v_note = '' THEN 'Preparation started' ELSE v_note END, auth.uid());
      PERFORM grocery_notify('ORDER_PREPARING', v_customer, p_order_id, 'Preparing', 'Your grocery order #' || p_order_id || ' is being prepared.');
    WHEN 'mark_packed' THEN
      IF v_from <> 'PREPARING' THEN RAISE EXCEPTION 'INVALID_TRANSITION'; END IF;
      v_to := 'PACKED';
      PERFORM grocery_record_history(p_order_id, v_from, v_to, v_role, CASE WHEN v_note = '' THEN 'Order packed' ELSE v_note END, auth.uid());
      PERFORM grocery_notify('ORDER_PACKED', v_customer, p_order_id, 'Order packed', 'Your grocery order #' || p_order_id || ' has been packed.');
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
      PERFORM grocery_notify('ORDER_OUT_FOR_DELIVERY', v_customer, p_order_id, 'Out for delivery', 'Your grocery order #' || p_order_id || ' is out for delivery.');
    WHEN 'delivered' THEN
      IF v_from <> 'OUT_FOR_DELIVERY' THEN RAISE EXCEPTION 'INVALID_TRANSITION'; END IF;
      v_to := 'DELIVERED';
      INSERT INTO grocery_delivery_details (order_id, delivered_at)
      VALUES (p_order_id, now())
      ON CONFLICT (order_id) DO UPDATE SET delivered_at = now();
      PERFORM grocery_record_history(p_order_id, v_from, v_to, v_role, CASE WHEN v_note = '' THEN 'Order delivered' ELSE v_note END, auth.uid());
      PERFORM grocery_notify('ORDER_DELIVERED', v_customer, p_order_id, 'Delivered', 'Your grocery order #' || p_order_id || ' has been delivered.');
    WHEN 'delivery_failed' THEN
      IF v_from NOT IN ('OUT_FOR_DELIVERY', 'PACKED') THEN RAISE EXCEPTION 'INVALID_TRANSITION'; END IF;
      v_to := 'DELIVERY_FAILED';
      INSERT INTO grocery_delivery_details (order_id, failed_at, failure_reason)
      VALUES (p_order_id, now(), v_note)
      ON CONFLICT (order_id) DO UPDATE SET failed_at = now(), failure_reason = v_note;
      PERFORM grocery_record_history(p_order_id, v_from, v_to, v_role, CASE WHEN v_note = '' THEN 'Delivery failed' ELSE v_note END, auth.uid());
      PERFORM grocery_notify('DELIVERY_FAILED', v_customer, p_order_id, 'Delivery failed', 'Your grocery order #' || p_order_id || ' could not be delivered.');
    WHEN 'add_delay' THEN
      v_to := v_from;
      UPDATE grocery_orders SET delay_reason = v_note, updated_at = now() WHERE id = p_order_id;
      PERFORM grocery_record_history(p_order_id, v_from, v_from, v_role, CASE WHEN v_note = '' THEN 'Order delayed' ELSE v_note END, auth.uid());
      PERFORM grocery_notify('ORDER_DELAYED', v_customer, p_order_id, 'Order delayed', 'Your grocery order #' || p_order_id || ' has been delayed. ' || v_note);
      PERFORM grocery_notify('ORDER_DELAYED', (SELECT id FROM auth.users WHERE email = '7398500509@onedistrict.app'), p_order_id,
        'Order delayed', 'Grocery order #' || p_order_id || ' delayed. ' || v_note);
    ELSE
      RAISE EXCEPTION 'UNKNOWN_ACTION';
  END CASE;

  IF v_to <> v_from THEN
    UPDATE grocery_orders SET status = v_to, updated_at = now() WHERE id = p_order_id;
  END IF;

  -- Store owner sees every milestone too (BOTH parties notified+ pushed).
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
      'Grocery order #' || p_order_id || ' is now ' || replace(v_to, '_', ' ') || '.'
    );
  END IF;

  -- Admin see-through for every major change
  IF p_action IN ('accept','reject','start_preparing','mark_packed','out_for_delivery','delivered','delivery_failed') THEN
    PERFORM grocery_notify(
      CASE p_action
        WHEN 'delivered' THEN 'ORDER_DELIVERED' WHEN 'delivery_failed' THEN 'DELIVERY_FAILED'
        WHEN 'accept' THEN 'ORDER_ACCEPTED' WHEN 'reject' THEN 'ORDER_REJECTED'
        WHEN 'start_preparing' THEN 'ORDER_PREPARING' WHEN 'mark_packed' THEN 'ORDER_PACKED'
        WHEN 'out_for_delivery' THEN 'ORDER_OUT_FOR_DELIVERY' END,
      (SELECT id FROM auth.users WHERE email = '7398500509@onedistrict.app'), p_order_id,
      'Grocery order ' || v_to, 'Grocery order #' || p_order_id || ' is now ' || replace(v_to, '_', ' ') || '.');
  END IF;

  RETURN jsonb_build_object('order_id', p_order_id, 'from', v_from, 'to', v_to);
END $$;

GRANT EXECUTE ON FUNCTION grocery_advance_status(BIGINT, TEXT, TEXT, TEXT, TEXT) TO authenticated;

-- ============================================================
-- VERIFY (should return rows after an order status change)
-- SELECT * FROM notifications WHERE order_id IS NOT NULL ORDER BY created_at DESC LIMIT 10;
-- ============================================================