-- 067_grocery_test_tools.sql
-- ---------------------------------------------------------------------------
-- TEMPORARY / TESTING ONLY.
--
-- Admin-only "clear grocery order history" helper used while Razorpay test
-- payments are being exercised, so test orders don't pile up in the customer,
-- store and admin history views.
--
-- REMOVAL (once testing is done):
--   DROP FUNCTION IF EXISTS public.admin_clear_grocery_order_history(text, boolean);
-- and set `kGroceryTestToolsEnabled = false` / delete the admin test-tools card.
-- ---------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION public.admin_clear_grocery_order_history(
  p_confirm         text,
  p_include_payouts boolean DEFAULT true
) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
  v_ids     bigint[];
  v_orders  int; v_items int; v_details int; v_hist int; v_settle int;
  v_support int; v_promo int; v_push int; v_notif int; v_payouts int := 0;
BEGIN
  IF NOT public.is_admin() THEN RAISE EXCEPTION 'UNAUTHORIZED'; END IF;
  IF p_confirm IS DISTINCT FROM 'CLEAR' THEN RAISE EXCEPTION 'CONFIRM_REQUIRED'; END IF;

  SELECT COALESCE(array_agg(id), '{}'::bigint[]) INTO v_ids
    FROM public.grocery_orders;

  -- Children first (scoped to grocery orders only), then the orders themselves.
  DELETE FROM public.grocery_push_log             WHERE order_id = ANY(v_ids);
  GET DIAGNOSTICS v_push = ROW_COUNT;

  DELETE FROM public.notifications                WHERE order_id = ANY(v_ids);
  GET DIAGNOSTICS v_notif = ROW_COUNT;

  DELETE FROM public.grocery_support_requests     WHERE order_id = ANY(v_ids);
  GET DIAGNOSTICS v_support = ROW_COUNT;

  DELETE FROM public.promo_redemptions            WHERE order_id = ANY(v_ids);
  GET DIAGNOSTICS v_promo = ROW_COUNT;

  DELETE FROM public.grocery_settlement_entries   WHERE order_id = ANY(v_ids);
  GET DIAGNOSTICS v_settle = ROW_COUNT;

  DELETE FROM public.grocery_delivery_details     WHERE order_id = ANY(v_ids);
  GET DIAGNOSTICS v_details = ROW_COUNT;

  DELETE FROM public.grocery_order_status_history WHERE order_id = ANY(v_ids);
  GET DIAGNOSTICS v_hist = ROW_COUNT;

  DELETE FROM public.grocery_order_items          WHERE order_id = ANY(v_ids);
  GET DIAGNOSTICS v_items = ROW_COUNT;

  DELETE FROM public.grocery_orders               WHERE id = ANY(v_ids);
  GET DIAGNOSTICS v_orders = ROW_COUNT;

  IF p_include_payouts THEN
    DELETE FROM public.store_payouts;
    GET DIAGNOSTICS v_payouts = ROW_COUNT;
  END IF;

  RETURN jsonb_build_object(
    'orders', v_orders,
    'order_items', v_items,
    'delivery_details', v_details,
    'status_history', v_hist,
    'settlement_entries', v_settle,
    'support_requests', v_support,
    'promo_redemptions', v_promo,
    'push_log', v_push,
    'notifications', v_notif,
    'store_payouts', v_payouts
  );
END $$;

REVOKE ALL ON FUNCTION public.admin_clear_grocery_order_history(text, boolean) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_clear_grocery_order_history(text, boolean) TO authenticated, service_role;
