-- ===========================================================================
-- 073_delivery_partner_packed_notify.sql
--
-- Closes the delivery-partner notification gaps + makes partner pushes
-- filterable on the device:
--
--   1. The assigned partner is now told when the store marks the order PACKED
--      (i.e. "ready for pickup"). Previously only the customer/store/admin
--      learned about ORDER_PACKED and the partner was never told the parcel
--      was waiting.
--   2. The role-tagging trigger (060) recognises ORDER_READY_FOR_PICKUP (and
--      ORDER_PACKED) so the new partner notice is tagged recipient_role =
--      'partner' instead of 'user'.
--   3. `grocery_push` now carries `recipient_role` and a `data_only` flag in
--      the push payload. Partner notifications are sent DATA-ONLY so the
--      delivery-partner app's background handler always runs (it can filter
--      the message and ring the loud whistle); a push that carries a
--      `notification` block is rendered by Android itself and never reaches
--      the app's filtering code.
--
-- Idempotent + safe to re-run.
-- Apply: supabase db query --linked -f supabase/migrations/073_delivery_partner_packed_notify.sql
-- ===========================================================================

-- ---------------------------------------------------------------------------
-- 1. Role tagging (060 body + ORDER_READY_FOR_PICKUP / ORDER_PACKED).
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.notifications_set_recipient_role()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = '' AS $$
DECLARE
  v_customer uuid;
  v_store_owner uuid;
  v_assigned_partner uuid;
BEGIN
  IF NEW.recipient_role IS NOT NULL AND NEW.recipient_role <> 'user' THEN
    RETURN NEW;
  END IF;

  IF NEW.notification_type = 'NEW_DELIVERY_OFFER' THEN
    NEW.recipient_role := 'partner';
    RETURN NEW;
  END IF;

  IF NEW.notification_type IN (
        'DELIVERY_ASSIGNED', 'ORDER_ACCEPTED', 'ORDER_REJECTED',
        'ORDER_PACKED', 'ORDER_READY_FOR_PICKUP',
        'ORDER_DELIVERED', 'DELIVERY_FAILED')
     AND NEW.order_id IS NOT NULL THEN
    SELECT o.customer_id, s.store_owner_id, dp.user_id
      INTO v_customer, v_store_owner, v_assigned_partner
    FROM public.grocery_orders o
    JOIN public.grocery_shops s ON s.id = o.store_id
    LEFT JOIN public.delivery_partners dp ON dp.id = o.delivery_partner_id
    WHERE o.id = NEW.order_id;

    IF v_assigned_partner IS NOT NULL
       AND NEW.recipient_user_id = v_assigned_partner
       AND NEW.recipient_user_id IS DISTINCT FROM v_customer
       AND NEW.recipient_user_id IS DISTINCT FROM v_store_owner THEN
      NEW.recipient_role := 'partner';
    END IF;
  END IF;

  RETURN NEW;
END $$;

-- ---------------------------------------------------------------------------
-- 2. grocery_push — add recipient_role + data_only to the payload.
--    (Signature changes, so drop the old 5-arg version first.)
-- ---------------------------------------------------------------------------
DROP FUNCTION IF EXISTS public.grocery_push(uuid, bigint, text, text, text);

CREATE OR REPLACE FUNCTION public.grocery_push(
  p_recipient uuid,
  p_order_id bigint,
  p_title text,
  p_body text,
  p_type text,
  p_data_only boolean DEFAULT false,
  p_role text DEFAULT 'user'
) RETURNS void
LANGUAGE plpgsql SET search_path = '' AS $fn$
DECLARE
  v_url TEXT;
  v_has_pg_net BOOLEAN;
BEGIN
  IF p_recipient IS NULL THEN RETURN; END IF;

  SELECT EXISTS (
    SELECT 1 FROM pg_proc p
    JOIN pg_namespace n ON n.oid = p.pronamespace
    WHERE n.nspname = 'net' AND p.proname = 'http_post'
  ) INTO v_has_pg_net;
  IF NOT v_has_pg_net THEN
    INSERT INTO public.grocery_push_log (recipient, order_id, action, result, error)
    VALUES (p_recipient, p_order_id, p_type, 'skipped', 'pg_net not installed');
    RETURN;
  END IF;

  SELECT COALESCE((SELECT value FROM public.grocery_config WHERE key = 'push_function_url'), '')
  INTO v_url;
  IF v_url = '' THEN
    INSERT INTO public.grocery_push_log (recipient, order_id, action, result, error)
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
        'data_only', p_data_only,
        'data', jsonb_build_object(
          'order_id', p_order_id,
          'type', p_type,
          'recipient_role', p_role)
      )
    );
  EXCEPTION WHEN OTHERS THEN
    INSERT INTO public.grocery_push_log (recipient, order_id, action, result, error)
    VALUES (p_recipient, p_order_id, p_type, 'error', SQLERRM);
  END;
END $fn$;

GRANT EXECUTE ON FUNCTION public.grocery_push(uuid, bigint, text, text, text, boolean, text)
  TO authenticated, service_role;

-- ---------------------------------------------------------------------------
-- 3. grocery_notify — read back the computed recipient_role and pass it (plus
--    data_only) to grocery_push. Partner rows go out data-only.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.grocery_notify(
  p_type text,
  p_recipient uuid,
  p_order_id bigint,
  p_title text,
  p_body text
) RETURNS void
LANGUAGE plpgsql SET search_path = '' AS $fn$
DECLARE
  v_role text := 'user';
BEGIN
  IF p_recipient IS NULL THEN RETURN; END IF;

  BEGIN
    INSERT INTO public.notifications (title, body, notification_type, recipient_user_id, order_id)
    VALUES (p_title, p_body, p_type, p_recipient, p_order_id)
    RETURNING recipient_role INTO v_role;
  EXCEPTION WHEN OTHERS THEN
    INSERT INTO public.grocery_push_log (recipient, order_id, action, result, error)
    VALUES (p_recipient, p_order_id, 'notify_insert:' || p_type, 'error', SQLERRM);
  END;

  PERFORM public.grocery_push(
    p_recipient, p_order_id, p_title, p_body, p_type,
    (v_role = 'partner'), v_role);
END $fn$;

-- ---------------------------------------------------------------------------
-- 4. grocery_advance_status_core (069 body) + tell the assigned partner when
--    the order is packed / ready for pickup.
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
        PERFORM grocery_notify('ORDER_ACCEPTED', v_partner_user, p_order_id,
          'Delivery approved by store',
          'The store approved order ' || COALESCE(v_order.order_no, '') || '. Get ready for pickup.');
        PERFORM grocery_notify('ORDER_ACCEPTED', v_customer, p_order_id, 'Order accepted',
          'Your order has been accepted by the store and a delivery partner is assigned.');
      ELSE
        PERFORM grocery_notify('ORDER_ACCEPTED', v_customer, p_order_id, 'Order accepted',
          'Your order has been accepted by the store. We are looking for a delivery partner.');
        PERFORM public.grocery_notify_nearby_partners(p_order_id);
      END IF;
    WHEN 'reject' THEN
      IF v_from <> 'PENDING_STORE_APPROVAL' THEN RAISE EXCEPTION 'INVALID_TRANSITION'; END IF;
      v_to := 'STORE_REJECTED';
      IF v_order.delivery_partner_id IS NOT NULL THEN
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
      IF v_from <> 'STORE_ACCEPTED' THEN RAISE EXCEPTION 'INVALID_TRANSITION'; END IF;
      v_to := 'PREPARING';
      PERFORM grocery_record_history(p_order_id, v_from, v_to, v_role, CASE WHEN v_note = '' THEN 'Preparation started' ELSE v_note END, auth.uid());
      PERFORM grocery_notify('ORDER_PREPARING', v_customer, p_order_id, 'Preparing', 'Your order is being prepared.');
    WHEN 'mark_packed' THEN
      IF v_from NOT IN ('STORE_ACCEPTED', 'PREPARING', 'DELIVERY_CONFIRMED') THEN RAISE EXCEPTION 'INVALID_TRANSITION'; END IF;
      v_to := 'PACKED';
      PERFORM grocery_record_history(p_order_id, v_from, v_to, v_role, CASE WHEN v_note = '' THEN 'Order packed' ELSE v_note END, auth.uid());
      PERFORM grocery_notify('ORDER_PACKED', v_customer, p_order_id, 'Order packed', 'Your order has been packed.');
      -- Tell the assigned partner the parcel is waiting for pickup.
      IF v_partner_user IS NOT NULL THEN
        PERFORM grocery_notify('ORDER_READY_FOR_PICKUP', v_partner_user, p_order_id,
          'Order ready for pickup',
          'Order ' || COALESCE(v_order.order_no, '') || ' is packed and ready for pickup.');
      END IF;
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
      IF v_from NOT IN (
        'PENDING_STORE_APPROVAL', 'WAITING_FOR_CUSTOMER_CONFIRMATION',
        'STORE_ACCEPTED', 'PREPARING', 'DELIVERY_CONFIRMED', 'PACKED', 'OUT_FOR_DELIVERY'
      ) THEN
        RAISE EXCEPTION 'INVALID_TRANSITION';
      END IF;
      v_to := v_from;
      UPDATE grocery_orders
         SET delay_reason = v_note,
             delay_minutes = LEAST(COALESCE(delay_minutes, 0) + 10, 120),
             estimated_delivery_at =
               CASE WHEN COALESCE(delay_minutes, 0) < 120
                    THEN COALESCE(estimated_delivery_at, now()) + interval '10 minutes'
                    ELSE estimated_delivery_at END,
             updated_at = now()
       WHERE id = p_order_id;
      PERFORM grocery_record_history(p_order_id, v_from, v_from, v_role, CASE WHEN v_note = '' THEN 'Order delayed by 10 minutes' ELSE v_note END, auth.uid());
      PERFORM grocery_notify('ORDER_DELAYED', v_customer, p_order_id, 'Order delayed',
        'Your order has been delayed by 10 minutes. ' || v_note);
      PERFORM grocery_notify('ORDER_DELAYED', (SELECT id FROM auth.users WHERE email = '7398500509@onedistrict.app'), p_order_id,
        'Order delayed', 'A grocery order has been delayed by 10 minutes. ' || v_note);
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

DO $$ BEGIN
  RAISE NOTICE '073: partner packed/pickup notification + data-only partner pushes ready.';
END $$;
