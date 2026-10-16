-- ===========================================================================
-- 058_grocery_auto_accept_on_payment.sql
--
-- AUTO-ACCEPT AT THE STORE + "RECEIVED ONLY WHEN PAID"
--
-- Flow change requested by the product owner:
--   * The store no longer approves orders manually. The moment an online
--     payment is confirmed, the order is auto-accepted by the store and the
--     delivery-partner search opens immediately (nearby partners get pinged).
--   * The grocery owner is still notified that a new order has been received.
--   * Nothing reaches the store (no NEW_ORDER notification, no order in its
--     inbox) until the payment is actually DONE. For online orders the order
--     sits in AWAITING_PAYMENT and grocery_place_order does NOT notify the
--     store; this migration makes the auto-accept happen inside
--     grocery_confirm_online_payment, i.e. strictly after payment.
--
-- This migration only rewrites public.grocery_confirm_online_payment; the
-- signature and grant are unchanged.
-- ===========================================================================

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
    -- Auto-accept: payment is done, so the store is considered to have
    -- accepted the order. No manual store approval step. This is the moment
    -- the order is "received" and the delivery-partner search begins.
    UPDATE public.grocery_orders
      SET status = 'STORE_ACCEPTED', updated_at = now()
      WHERE id = p_order_id;
    PERFORM public.grocery_record_history(
      p_order_id, 'AWAITING_PAYMENT', 'STORE_ACCEPTED', 'system',
      'Payment received — order auto-accepted and sent for delivery', v_order.customer_id);

    -- Tell the grocery owner a paid order has been received.
    SELECT * INTO v_store FROM public.grocery_shops WHERE id = v_order.store_id;
    IF v_store.id IS NOT NULL THEN
      PERFORM public.grocery_notify('NEW_ORDER', v_store.store_owner_id, p_order_id,
        'New Grocery Order',
        'A paid grocery order has been received. Please prepare it for pickup.');
    END IF;
    PERFORM public.grocery_notify('NEW_ORDER', (SELECT id FROM auth.users WHERE email = '7398500509@onedistrict.app'), p_order_id,
      'New Grocery Order', 'A paid grocery order has been received.');

    -- Confirm to the customer and start looking for a delivery partner.
    PERFORM public.grocery_notify('ORDER_ACCEPTED', v_order.customer_id, p_order_id,
      'Order accepted',
      'Payment received. Your order is confirmed and we are looking for a delivery partner.');
    PERFORM public.grocery_notify_nearby_partners(p_order_id);
  END IF;

  RETURN jsonb_build_object('order_id', p_order_id, 'payment_status', 'paid', 'status', (SELECT status FROM public.grocery_orders WHERE id = p_order_id));
END $$;

REVOKE EXECUTE ON FUNCTION public.grocery_confirm_online_payment(BIGINT, TEXT, TEXT) FROM anon, authenticated;
