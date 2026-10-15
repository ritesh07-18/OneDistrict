-- ===========================================================================
-- 054_grocery_item_reject_refund.sql
--
-- STORE-SIDE ITEM REJECTION + AUTOMATIC REFUND
--
-- When a store accepts an order, the customer has usually ALREADY paid the
-- full amount online. If a product turns out to be out of stock, the store
-- must be able to:
--   1. reject that single line item,
--   2. keep the order moving with the remaining items (no customer
--      confirmation round-trip), and
--   3. have the overpaid amount refunded automatically.
--
-- This migration:
--   * adds refund bookkeeping columns to grocery_orders,
--   * records the captured amount (paid_amount) when an online payment is
--     confirmed, so a refund is always computed against what was really paid,
--   * rewrites grocery_review_items to drop unavailable lines, reprice the
--     order, mark a refund as 'pending' and NOT park the order in
--     WAITING_FOR_CUSTOMER_CONFIRMATION,
--   * adds a service-role-only grocery_mark_refund RPC for the refund edge
--     function to record the Razorpay result,
--   * exposes the new columns through v_grocery_orders.
--
-- The actual Razorpay refund is performed by the `grocery-refund` edge
-- function (it holds the secret); the store app calls it right after review.
-- ===========================================================================

-- ─────────────────────────────────────────────────────────────
-- 1. Refund bookkeeping columns
-- ─────────────────────────────────────────────────────────────
ALTER TABLE public.grocery_orders
  ADD COLUMN IF NOT EXISTS paid_amount      numeric(10,2) NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS refund_amount    numeric(10,2) NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS refunded_amount  numeric(10,2) NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS refund_status     text          NOT NULL DEFAULT 'none',
  ADD COLUMN IF NOT EXISTS refund_id         text          NOT NULL DEFAULT '',
  ADD COLUMN IF NOT EXISTS refunded_at       timestamptz;

-- Backfill paid_amount for orders that were already captured online.
UPDATE public.grocery_orders
   SET paid_amount = total
 WHERE paid_amount = 0
   AND payment_status = 'paid'
   AND payment_method = 'online';

-- ─────────────────────────────────────────────────────────────
-- 2. CONFIRM ONLINE PAYMENT — also stamp the captured amount so a later
--    partial refund is computed against what the customer really paid.
-- ─────────────────────────────────────────────────────────────
CREATE OR REPLACE FUNCTION public.grocery_confirm_online_payment(
  p_order_id BIGINT,
  p_payment_id TEXT,
  p_signature TEXT
) RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
  v_order RECORD;
  v_store RECORD;
BEGIN
  SELECT * INTO v_order FROM public.grocery_orders WHERE id = p_order_id;
  IF v_order.id IS NULL THEN RAISE EXCEPTION 'ORDER_NOT_FOUND'; END IF;

  IF v_order.payment_status = 'paid' THEN
    RETURN jsonb_build_object('order_id', p_order_id, 'payment_status', 'paid', 'status', v_order.status);
  END IF;

  UPDATE public.grocery_orders
    SET payment_status = 'paid',
        paid_amount = v_order.total,
        gateway_payment_id = COALESCE(p_payment_id, gateway_payment_id),
        gateway_signature = COALESCE(p_signature, gateway_signature),
        updated_at = now()
    WHERE id = p_order_id;

  IF v_order.status = 'AWAITING_PAYMENT' THEN
    UPDATE public.grocery_orders SET status = 'PENDING_STORE_APPROVAL', updated_at = now() WHERE id = p_order_id;
    PERFORM public.grocery_record_history(p_order_id, 'AWAITING_PAYMENT', 'PENDING_STORE_APPROVAL', 'system', 'Payment received — order forwarded to store', v_order.customer_id);

    SELECT * INTO v_store FROM public.grocery_shops WHERE id = v_order.store_id;
    IF v_store.id IS NOT NULL THEN
      PERFORM public.grocery_notify('NEW_ORDER', v_store.store_owner_id, p_order_id,
        'New Grocery Order', 'A new grocery order has been received.');
    END IF;
    PERFORM public.grocery_notify('NEW_ORDER', (SELECT id FROM auth.users WHERE email = '7398500509@onedistrict.app'), p_order_id,
      'New Grocery Order', 'A new grocery order has been received.');
  END IF;

  RETURN jsonb_build_object('order_id', p_order_id, 'payment_status', 'paid', 'status', (SELECT status FROM public.grocery_orders WHERE id = p_order_id));
END $$;

REVOKE EXECUTE ON FUNCTION public.grocery_confirm_online_payment(BIGINT, TEXT, TEXT) FROM anon, authenticated;

-- ─────────────────────────────────────────────────────────────
-- 3. REVIEW ITEMS — reject individual lines, proceed, mark refund pending.
--    No WAITING_FOR_CUSTOMER_CONFIRMATION. The order keeps its current status
--    so the store can go straight on to packing.
-- ─────────────────────────────────────────────────────────────
CREATE OR REPLACE FUNCTION public.grocery_review_items(p_order_id BIGINT, p_items JSONB)
RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
  v_order RECORD;
  v_item JSONB;
  v_oi RECORD;
  v_store RECORD;
  v_available_count INT := 0;
  v_unavailable_count INT := 0;
  v_total_count INT := 0;
  v_new_subtotal NUMERIC := 0;
  v_new_total NUMERIC := 0;
  v_paid NUMERIC := 0;
  v_refund NUMERIC := 0;
  v_new_status TEXT;
  v_role TEXT;
  v_customer UUID;
BEGIN
  SELECT * INTO v_order FROM public.grocery_orders WHERE id = p_order_id;
  IF v_order.id IS NULL THEN RAISE EXCEPTION 'ORDER_NOT_FOUND'; END IF;

  SELECT * INTO v_store FROM public.grocery_shops WHERE id = v_order.store_id;
  IF NOT (
    v_store.store_owner_id = auth.uid()
    OR auth.jwt() ->> 'is_admin' = 'true'
    OR auth.jwt() ->> 'email' = '7398500509@onedistrict.app'
  ) THEN RAISE EXCEPTION 'UNAUTHORIZED'; END IF;

  IF v_order.status NOT IN ('STORE_ACCEPTED', 'PREPARING', 'DELIVERY_CONFIRMED') THEN
    RAISE EXCEPTION 'INVALID_STATUS: %', v_order.status;
  END IF;

  v_customer := v_order.customer_id;
  v_role := CASE WHEN auth.jwt() ->> 'is_admin' = 'true' OR auth.jwt() ->> 'email' = '7398500509@onedistrict.app' THEN 'admin' ELSE 'store' END;

  FOR v_item IN SELECT * FROM jsonb_array_elements(p_items) LOOP
    v_total_count := v_total_count + 1;
    v_oi := NULL;
    SELECT * INTO v_oi FROM public.grocery_order_items
      WHERE id = (v_item->>'item_id')::bigint AND order_id = p_order_id;
    IF v_oi.id IS NULL THEN CONTINUE; END IF;

    IF (v_item->>'available')::boolean = true THEN
      UPDATE public.grocery_order_items
         SET availability = 'available', is_customer_approved = true
       WHERE id = v_oi.id;
      v_available_count := v_available_count + 1;
    ELSE
      UPDATE public.grocery_order_items
         SET availability = 'unavailable', is_customer_approved = false
       WHERE id = v_oi.id;
      v_unavailable_count := v_unavailable_count + 1;
    END IF;
  END LOOP;

  -- Reprice from the surviving lines (mirrors grocery_customer_confirm).
  SELECT COALESCE(SUM(price_at_order * qty), 0) INTO v_new_subtotal
    FROM public.grocery_order_items
   WHERE order_id = p_order_id AND availability = 'available';

  v_new_status := v_order.status;

  IF v_available_count = 0 THEN
    -- Nothing left to fulfil: reject the order and refund everything.
    v_new_subtotal := 0;
    v_new_total := 0;
    v_new_status := 'STORE_REJECTED';
  ELSE
    v_new_total := v_new_subtotal + v_order.delivery_charge;
  END IF;

  -- Refund = what the customer actually paid minus the new order value.
  -- Only prepaid online orders have money to give back.
  IF v_order.payment_status = 'paid' AND v_order.payment_method = 'online' THEN
    v_paid := COALESCE(NULLIF(v_order.paid_amount, 0), v_order.total);
    v_refund := GREATEST(0, ROUND(v_paid - v_new_total, 2));
  ELSE
    v_refund := 0;
  END IF;

  UPDATE public.grocery_orders
     SET subtotal = v_new_subtotal,
         total = v_new_total,
         status = v_new_status,
         refund_amount = v_refund,
         refund_status = CASE
             WHEN v_refund <= 0 THEN 'none'
             WHEN refunded_amount >= v_refund THEN 'processed'
             ELSE 'pending' END,
         updated_at = now()
   WHERE id = p_order_id;

  PERFORM public.grocery_record_history(
    p_order_id, v_order.status, v_new_status, v_role,
    CASE WHEN v_unavailable_count > 0
      THEN v_unavailable_count || ' item(s) unavailable — order proceeds' ||
           CASE WHEN v_refund > 0 THEN '; refund of Rs ' || v_refund || ' initiated' ELSE '' END
      ELSE 'Order reviewed: all items available' END,
    auth.uid());

  IF v_unavailable_count > 0 THEN
    PERFORM public.grocery_notify('ITEM_UNAVAILABLE', v_customer, p_order_id,
      'Some items unavailable',
      v_unavailable_count || ' item(s) were out of stock and have been removed.' ||
      CASE WHEN v_refund > 0 THEN ' A refund of Rs ' || v_refund || ' has been initiated.' ELSE '' END);
    PERFORM public.grocery_notify('ORDER_UPDATED', v_customer, p_order_id,
      'Order updated', 'Your updated order total is Rs ' || v_new_total || '.');
  ELSE
    PERFORM public.grocery_notify('ORDER_UPDATED', v_customer, p_order_id,
      'Order confirmed available', 'All items in your order are available.');
  END IF;

  RETURN jsonb_build_object(
    'order_id', p_order_id,
    'status', v_new_status,
    'available_count', v_available_count,
    'unavailable_count', v_unavailable_count,
    'total_count', v_total_count,
    'subtotal', v_new_subtotal,
    'total', v_new_total,
    'refund_amount', v_refund,
    'refund_status', CASE WHEN v_refund > 0 THEN 'pending' ELSE 'none' END,
    'refund_pending', (v_refund > 0));
END $$;

GRANT EXECUTE ON FUNCTION public.grocery_review_items(BIGINT, JSONB) TO authenticated;

-- ─────────────────────────────────────────────────────────────
-- 4. MARK REFUND — called only by the grocery-refund edge function (service
--    role). p_amount is the amount just refunded NOW and is added to the
--    running refunded_amount. Status becomes 'processed' once the customer has
--    been made whole, otherwise stays 'pending' for a later increment.
-- ─────────────────────────────────────────────────────────────
CREATE OR REPLACE FUNCTION public.grocery_mark_refund(
  p_order_id BIGINT,
  p_status TEXT,
  p_refund_id TEXT DEFAULT '',
  p_amount NUMERIC DEFAULT NULL
) RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
  v_order RECORD;
  v_just NUMERIC := COALESCE(p_amount, 0);
BEGIN
  IF p_status NOT IN ('processed', 'failed', 'pending', 'none') THEN
    RAISE EXCEPTION 'INVALID_REFUND_STATUS';
  END IF;

  SELECT * INTO v_order FROM public.grocery_orders WHERE id = p_order_id;
  IF v_order.id IS NULL THEN RAISE EXCEPTION 'ORDER_NOT_FOUND'; END IF;

  IF p_status = 'processed' THEN
    UPDATE public.grocery_orders
       SET refunded_amount = refunded_amount + v_just,
           refund_id = COALESCE(NULLIF(p_refund_id, ''), refund_id),
           refund_status = CASE
               WHEN refunded_amount + v_just >= refund_amount THEN 'processed'
               ELSE 'pending' END,
           refunded_at = now(),
           updated_at = now()
     WHERE id = p_order_id;
  ELSE
    UPDATE public.grocery_orders
       SET refund_status = p_status,
           updated_at = now()
     WHERE id = p_order_id;
  END IF;

  IF p_status = 'processed' THEN
    PERFORM public.grocery_notify('ORDER_UPDATED', v_order.customer_id, p_order_id,
      'Refund processed',
      'A refund of Rs ' || v_just || ' has been processed to your original payment method.');
  END IF;

  RETURN (
    SELECT jsonb_build_object(
      'order_id', id,
      'refund_status', refund_status,
      'refund_amount', refund_amount,
      'refunded_amount', refunded_amount,
      'refund_id', refund_id)
    FROM public.grocery_orders WHERE id = p_order_id);
END $$;

REVOKE EXECUTE ON FUNCTION public.grocery_mark_refund(BIGINT, TEXT, TEXT, NUMERIC) FROM anon, authenticated;

-- ─────────────────────────────────────────────────────────────
-- 5. v_grocery_orders — expose the new fields (latest definition was 043).
-- ─────────────────────────────────────────────────────────────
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
       o.refunded_at
FROM public.grocery_orders o
JOIN public.grocery_shops st ON st.id = o.store_id
LEFT JOIN LATERAL (
  SELECT COALESCE(p.name, ''::text) AS user_metadata_name
  FROM public.profiles p
  WHERE p.id = o.customer_id
) u ON true
LEFT JOIN public.grocery_delivery_details dd ON dd.order_id = o.id;

REVOKE ALL ON public.v_grocery_orders FROM anon, authenticated;
GRANT SELECT ON public.v_grocery_orders TO anon, authenticated;

DO $$ BEGIN
  RAISE NOTICE '054: store item rejection + automatic refund ready.';
END $$;
