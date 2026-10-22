-- ===========================================================================
-- 068_grocery_delivery_eta.sql
--
-- Delivery ETA for grocery orders.
--
--   * grocery_orders.estimated_delivery_at — set to now() + 30 minutes when the
--     order is placed (column default), so the customer sees a "usually 30
--     minutes" promise.
--   * grocery_orders.delay_minutes — accumulated store-added delay, in minutes.
--   * grocery_advance_status_core('add_delay') — every delay the store adds
--     pushes estimated_delivery_at forward by 10 minutes and adds 10 to
--     delay_minutes, so the customer's ETA grows with the delay instead of
--     staying frozen.
--   * v_grocery_orders — exposes the two new columns.
--
-- Non-destructive: existing orders are backfilled to created_at + 30 min.
--
-- Apply: supabase db query --linked -f supabase/migrations/068_grocery_delivery_eta.sql
-- ===========================================================================

-- ---------------------------------------------------------------------------
-- 1. Columns: 30-minute default ETA + accumulated delay minutes.
-- ---------------------------------------------------------------------------
ALTER TABLE public.grocery_orders
  ADD COLUMN IF NOT EXISTS estimated_delivery_at TIMESTAMPTZ
    DEFAULT (now() + interval '30 minutes'),
  ADD COLUMN IF NOT EXISTS delay_minutes INT NOT NULL DEFAULT 0;

-- Backfill orders created before this migration (and any row where the default
-- did not stick) so every live order has an ETA.
UPDATE public.grocery_orders
   SET estimated_delivery_at = created_at + interval '30 minutes'
 WHERE estimated_delivery_at IS NULL;

COMMENT ON COLUMN public.grocery_orders.estimated_delivery_at IS
  'Promised delivery time: placed + 30 min, pushed +10 min per store delay.';
COMMENT ON COLUMN public.grocery_orders.delay_minutes IS
  'Total minutes of store-added delay (10 per add_delay action).';

-- ---------------------------------------------------------------------------
-- 2. Authoritative state machine (059 body) — add_delay now bumps the ETA.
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
      -- Each store-added delay pushes the promised delivery +10 minutes.
      UPDATE grocery_orders
         SET delay_reason = v_note,
             delay_minutes = COALESCE(delay_minutes, 0) + 10,
             estimated_delivery_at =
               COALESCE(estimated_delivery_at, created_at + interval '30 minutes')
               + interval '10 minutes',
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
-- 3. Expose the ETA + delay minutes on the order view (066 body + 2 columns).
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
       dp.phone AS delivery_partner_phone,
       o.mrp_subtotal,
       o.product_collected,
       o.special_discount_applied,
       o.estimated_delivery_at,
       o.delay_minutes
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
  RAISE NOTICE '068: grocery delivery ETA (30 min base, +10 min per delay) ready.';
END $$;
