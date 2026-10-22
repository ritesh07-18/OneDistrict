-- ===========================================================================
-- 069_grocery_flow_hardening.sql
--
-- Closes the loopholes found while reviewing the grocery order -> delivery
-- flow. All four changes are additive / non-destructive.
--
--   1. add_delay is only valid while the order is still in flight, and the
--      accumulated delay is capped (120 min). Previously any status — even
--      DELIVERED / CUSTOMER_CANCELLED / STORE_REJECTED — could be "delayed",
--      and a store could push the ETA forward without bound.
--   2. Closing an order (CUSTOMER_CANCELLED / STORE_REJECTED / DELIVERY_FAILED)
--      on a paid online order now auto-flags a full refund (refund_status =
--      'pending', refund_amount = paid amount) so the store/admin refund queue
--      and the customer's tracking screen actually show the money owed. The
--      item-review path already sets its own partial refund and is left alone.
--   3. The promised delivery ETA now honours the order type: 'large' orders get
--      a 120-minute base instead of pretending everything is 30 minutes.
--   4. A stale delivery claim (partner holds an order that the store never
--      approved) is released by a scheduled job so the partner is freed and the
--      order keeps looking for a delivery partner instead of hanging forever.
--
-- Apply: supabase db query --linked -f supabase/migrations/069_grocery_flow_hardening.sql
-- ===========================================================================

-- ---------------------------------------------------------------------------
-- 1. Per-order-type base ETA (30 min normal, 120 min large).
--    The BEFORE INSERT trigger owns estimated_delivery_at on insert; the 068
--    column default stays as a fallback for any path that bypasses the trigger.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.grocery_set_eta() RETURNS trigger
LANGUAGE plpgsql SET search_path = '' AS $$
BEGIN
  NEW.estimated_delivery_at := now() +
    CASE WHEN NEW.order_type = 'large'
         THEN interval '120 minutes'
         ELSE interval '30 minutes' END;
  RETURN NEW;
END $$;

DROP TRIGGER IF EXISTS grocery_orders_set_eta ON public.grocery_orders;
CREATE TRIGGER grocery_orders_set_eta
  BEFORE INSERT ON public.grocery_orders
  FOR EACH ROW EXECUTE FUNCTION public.grocery_set_eta();

-- ---------------------------------------------------------------------------
-- 2. Auto-flag a refund when a paid online order is closed.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.grocery_flag_refund_on_close() RETURNS trigger
LANGUAGE plpgsql SET search_path = '' AS $$
DECLARE
  v_due NUMERIC;
BEGIN
  IF NEW.status IN ('CUSTOMER_CANCELLED', 'STORE_REJECTED', 'DELIVERY_FAILED')
     AND NEW.payment_status = 'paid'
     AND NEW.payment_method = 'online'
     AND COALESCE(NEW.refund_status, 'none') = 'none'
     AND COALESCE(NEW.refund_amount, 0) = 0
  THEN
    v_due := COALESCE(NULLIF(NEW.paid_amount, 0), NEW.total, 0);
    IF v_due > 0 THEN
      NEW.refund_amount := v_due;
      NEW.refund_status := 'pending';
    END IF;
  END IF;
  RETURN NEW;
END $$;

DROP TRIGGER IF EXISTS grocery_orders_flag_refund ON public.grocery_orders;
CREATE TRIGGER grocery_orders_flag_refund
  BEFORE UPDATE OF status ON public.grocery_orders
  FOR EACH ROW
  WHEN (OLD.status IS DISTINCT FROM NEW.status)
  EXECUTE FUNCTION public.grocery_flag_refund_on_close();

-- ---------------------------------------------------------------------------
-- 3. State machine (068 body) — add_delay requires an in-flight order and is
--    capped at 120 minutes of accumulated delay.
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
      -- Only an in-flight order can be delayed; a closed order must not be.
      IF v_from NOT IN (
        'PENDING_STORE_APPROVAL', 'WAITING_FOR_CUSTOMER_CONFIRMATION',
        'STORE_ACCEPTED', 'PREPARING', 'DELIVERY_CONFIRMED', 'PACKED', 'OUT_FOR_DELIVERY'
      ) THEN
        RAISE EXCEPTION 'INVALID_TRANSITION';
      END IF;
      v_to := v_from;
      -- Push the promised delivery +10 minutes, but never past the 120-minute cap.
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

-- ---------------------------------------------------------------------------
-- 4. Release stale partner claims so a silent store cannot trap a partner.
--    Runs every 10 minutes. Purely a release — the order is not cancelled, so
--    there is no refund side-effect; the customer is merely told the search
--    continues.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.grocery_release_stale_claims(p_minutes INT DEFAULT 45)
RETURNS INT LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
  v_row RECORD;
  v_count INT := 0;
BEGIN
  FOR v_row IN
    SELECT o.id, o.delivery_partner_id, o.customer_id
    FROM public.grocery_orders o
    WHERE o.status = 'PENDING_STORE_APPROVAL'
      AND o.delivery_partner_id IS NOT NULL
      AND o.delivery_assigned_at IS NOT NULL
      AND o.delivery_assigned_at < now() - make_interval(mins => p_minutes)
    FOR UPDATE SKIP LOCKED
  LOOP
    UPDATE public.grocery_orders
       SET delivery_partner_id = NULL,
           delivery_assignment_type = NULL,
           delivery_assigned_at = NULL,
           updated_at = now()
     WHERE id = v_row.id;

    UPDATE public.delivery_partners
       SET availability = 'online', updated_at = now()
     WHERE id = v_row.delivery_partner_id AND availability = 'busy';

    PERFORM public.grocery_record_history(
      v_row.id, 'PENDING_STORE_APPROVAL', 'PENDING_STORE_APPROVAL', 'system',
      'Released stale delivery claim (store did not respond in time)', NULL);

    PERFORM public.grocery_notify(
      'DELIVERY_RELEASED', v_row.customer_id, v_row.id,
      'Still finding a delivery partner',
      'The previous delivery partner was released. We are still looking for someone to deliver your order.');

    v_count := v_count + 1;
  END LOOP;
  RETURN v_count;
END $$;

REVOKE ALL ON FUNCTION public.grocery_release_stale_claims(INT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.grocery_release_stale_claims(INT) TO service_role;

DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_extension WHERE extname = 'pg_cron') THEN
    IF EXISTS (SELECT 1 FROM cron.job WHERE jobname = 'grocery-release-stale-claims') THEN
      PERFORM cron.unschedule('grocery-release-stale-claims');
    END IF;
    PERFORM cron.schedule(
      'grocery-release-stale-claims',
      '*/10 * * * *',
      $cron$SELECT public.grocery_release_stale_claims(45);$cron$
    );
  ELSE
    RAISE NOTICE 'pg_cron not installed - schedule grocery_release_stale_claims manually.';
  END IF;
END $$;

DO $$ BEGIN
  RAISE NOTICE '069: grocery flow hardening ready.';
END $$;
