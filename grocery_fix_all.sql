-- ============================================================
-- GROCERY: ONE-FILE FIX  (realtime + store hours + safe FCM push)
-- Run in Supabase SQL Editor. Safe to re-run.
--
-- Fixes in one pass:
--   1. `notifications` is MISSING from the supabase_realtime publication,
--      so in-app notification snackbars NEVER fire on either side
--      (even though rows are inserted). Added here.
--   2. `grocery_orders` / `notifications` replica identity is set to FULL
--      so realtime UPDATE events (with customer_id / store_id filters)
--      actually deliver — otherwise the customer/store snackbar on status
--      changes silently never arrives.
--   3. `grocery_shops` RLS only allowed ADMIN to update (grocery_setup.sql
--      strips the owner branch). The store owner is now allowed to update
--      THEIR OWN shop — this is what fixes the opening/closing time error.
--   4. `grocery_push` now detects pg_net correctly (any net.http_post
--      signature), never raises on a bad push, and records failures in
--      `grocery_push_log` so we can see exactly why a push is skipped.
--   5. `grocery_notify` can never break an order action — the in-app
--      insert is best-effort and logged.
--   6. Full `grocery_advance_status` rewrite bundled here, so running
--      ONLY this file wires customer + store owner + admin notifications
--      and FCM pushes for every order milestone (a superset of
--      grocery_order_push.sql).
-- ============================================================

-- ------------------------------------------------------------
-- 1. REALTIME: notifications in the live publication
-- ------------------------------------------------------------
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_publication_tables
    WHERE pubname = 'supabase_realtime' AND schemaname = 'public' AND tablename = 'notifications'
  ) THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE notifications;
  END IF;
END $$;

-- FULL replica identity => UPDATE events carry every column, so the app's
-- realtime filters (customer_id / store_id / order_id) actually match.
ALTER TABLE notifications REPLICA IDENTITY FULL;
ALTER TABLE grocery_orders REPLICA IDENTITY FULL;

-- ------------------------------------------------------------
-- 2. STORE HOURS: allow the STORE OWNER (not just admin) to update
--    their own shop row (fixes "opening/closing time not saving").
-- ------------------------------------------------------------
ALTER TABLE grocery_shops
  ADD COLUMN IF NOT EXISTS opening_hours TEXT DEFAULT '',
  ADD COLUMN IF NOT EXISTS closing_hours TEXT DEFAULT '',
  ADD COLUMN IF NOT EXISTS operating_status TEXT DEFAULT 'open',
  ADD COLUMN IF NOT EXISTS next_open_time TEXT DEFAULT '',
  ADD COLUMN IF NOT EXISTS expected_delivery_window TEXT DEFAULT 'Same-day delivery',
  ADD COLUMN IF NOT EXISTS service_radius_km NUMERIC(6,2) DEFAULT 5,
  ADD COLUMN IF NOT EXISTS delivery_available BOOLEAN DEFAULT true,
  ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ DEFAULT now(),
  ADD COLUMN IF NOT EXISTS store_owner_id UUID REFERENCES auth.users(id);

ALTER TABLE grocery_shops ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Anyone can view grocery shops" ON grocery_shops;
CREATE POLICY "Anyone can view grocery shops" ON grocery_shops
  FOR SELECT USING (true);

DROP POLICY IF EXISTS "Admins can manage grocery shops" ON grocery_shops;
CREATE POLICY "Admins can manage grocery shops" ON grocery_shops
  FOR ALL USING (
    auth.role() = 'authenticated' AND (
      auth.jwt() ->> 'is_admin' = 'true'
      OR auth.jwt() ->> 'email' = '7398500509@onedistrict.app'
      OR auth.uid() = store_owner_id
    )
  )
  WITH CHECK (
    auth.role() = 'authenticated' AND (
      auth.jwt() ->> 'is_admin' = 'true'
      OR auth.jwt() ->> 'email' = '7398500509@onedistrict.app'
      OR (auth.uid() = store_owner_id AND store_owner_id = (SELECT store_owner_id FROM grocery_shops WHERE id = grocery_shops.id))
    )
  );

-- ------------------------------------------------------------
-- 3. PUSH LOG + BULLETPROOF PUSH
-- ------------------------------------------------------------
CREATE TABLE IF NOT EXISTS grocery_push_log (
  id BIGSERIAL PRIMARY KEY,
  recipient UUID,
  order_id BIGINT,
  action TEXT,
  result TEXT,
  error TEXT,
  created_at TIMESTAMPTZ DEFAULT now()
);
ALTER TABLE grocery_push_log ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Service role read push log" ON grocery_push_log;
CREATE POLICY "Service role read push log" ON grocery_push_log
  FOR SELECT USING (auth.role() = 'service_role');

-- Ensure the edge-function URL config exists (no-op if already there).
INSERT INTO grocery_config (key, value)
VALUES ('push_function_url', 'https://ickujephaolrspezvpoi.supabase.co/functions/v1/order-push-notify')
ON CONFLICT (key) DO NOTHING;

-- Internal: fire an FCM push to ONE recipient for an order event.
-- Never raises; on any problem it only logs to grocery_push_log.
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
  v_req_id BIGINT;
BEGIN
  IF p_recipient IS NULL THEN RETURN; END IF;

  -- pg_net present if ANY net.http_post exists (don't hard-code the signature).
  SELECT EXISTS (
    SELECT 1 FROM pg_proc p
    JOIN pg_namespace n ON n.oid = p.pronamespace
    WHERE n.nspname = 'net' AND p.proname = 'http_post'
  ) INTO v_has_pg_net;
  IF NOT v_has_pg_net THEN
    INSERT INTO grocery_push_log (recipient, order_id, action, result, error)
    VALUES (p_recipient, p_order_id, p_type, 'skipped', 'pg_net not installed');
    RETURN;
  END IF;

  SELECT COALESCE((SELECT value FROM grocery_config WHERE key = 'push_function_url'), '')
  INTO v_url;
  IF v_url = '' THEN
    INSERT INTO grocery_push_log (recipient, order_id, action, result, error)
    VALUES (p_recipient, p_order_id, p_type, 'skipped', 'push_function_url empty');
    RETURN;
  END IF;

  BEGIN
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
  EXCEPTION WHEN OTHERS THEN
    INSERT INTO grocery_push_log (recipient, order_id, action, result, error)
    VALUES (p_recipient, p_order_id, p_type, 'error', SQLERRM);
  END;
END $$;

-- Internal: create in-app notification AND send the FCM push.
-- Never raises — the order action keeps working even if notification/push
-- infra has a problem (both are best-effort and logged).
CREATE OR REPLACE FUNCTION grocery_notify(
  p_type TEXT,
  p_recipient UUID,
  p_order_id BIGINT,
  p_title TEXT,
  p_body TEXT
) RETURNS VOID LANGUAGE plpgsql AS $$
BEGIN
  IF p_recipient IS NULL THEN RETURN; END IF;

  BEGIN
    INSERT INTO notifications (title, body, notification_type, recipient_user_id, order_id)
    VALUES (p_title, p_body, p_type, p_recipient, p_order_id);
  EXCEPTION WHEN OTHERS THEN
    INSERT INTO grocery_push_log (recipient, order_id, action, result, error)
    VALUES (p_recipient, p_order_id, 'notify_insert:' || p_type, 'error', SQLERRM);
  END;

  PERFORM grocery_push(p_recipient, p_order_id, p_title, p_body, p_type);
END $$;

-- ------------------------------------------------------------
-- 4. STORE-SIDE VISIBILITY ON EVERY MILESTONE (full rewrite)
--    grocery_advance_status notifies CUSTOMER + STORE OWNER + ADMIN
--    at each step, via the bulletproof grocery_notify above.
-- ------------------------------------------------------------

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

  CASE v_action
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

  -- Store owner sees every milestone too (BOTH parties notified + pushed).
  IF v_action IN ('accept','reject','start_preparing','mark_packed','out_for_delivery','delivered','delivery_failed') THEN
    PERFORM grocery_notify(
      CASE v_action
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
  IF v_action IN ('accept','reject','start_preparing','mark_packed','out_for_delivery','delivered','delivery_failed') THEN
    PERFORM grocery_notify(
      CASE v_action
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

-- ------------------------------------------------------------
-- VERIFY
-- ------------------------------------------------------------
-- Realtime membership:
--   SELECT t.tablename FROM pg_publication_tables t
--   WHERE pubname = 'supabase_realtime' AND schemaname = 'public'
--   ORDER BY tablename;
--
-- Push log (after testing an order):
--   SELECT * FROM grocery_push_log ORDER BY id DESC LIMIT 10;