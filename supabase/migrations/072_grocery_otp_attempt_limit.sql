-- ===========================================================================
-- 072_grocery_otp_attempt_limit.sql
--
-- Brute-force protection for the per-user delivery code added in 071.
--
-- 071 verifies the code but lets a caller retry indefinitely — a 4-digit code
-- is only 10 000 combinations, so an assigned partner could eventually guess
-- it and mark an undelivered order DELIVERED. This migration caps wrong-code
-- attempts per order and resets the counter when the order is reassigned.
--
-- Contract change (partner app already handles it):
--   wrong code  → { error: 'INVALID_OTP', attempts_left: <n> }   (was: raise)
--   locked out  → { error: 'OTP_LOCKED' }
--   no code     → { error: 'OTP_NOT_AVAILABLE' }
-- The JSON error is *returned* (not raised) so the attempt counter commits —
-- a RAISE would roll the whole transaction back and lose the count.
--
-- Apply: supabase db query --linked -f supabase/migrations/072_grocery_otp_attempt_limit.sql
-- ===========================================================================

-- ---------------------------------------------------------------------------
-- 1. Per-order wrong-code counter.
-- ---------------------------------------------------------------------------
ALTER TABLE public.grocery_delivery_details
  ADD COLUMN IF NOT EXISTS otp_attempts int NOT NULL DEFAULT 0;

-- Reset the counter whenever the order is reassigned to another partner.
CREATE OR REPLACE FUNCTION public.grocery_reset_otp_attempts() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
BEGIN
  UPDATE public.grocery_delivery_details SET otp_attempts = 0 WHERE order_id = NEW.id;
  RETURN NEW;
END $$;

DROP TRIGGER IF EXISTS grocery_orders_reset_otp_attempts ON public.grocery_orders;
CREATE TRIGGER grocery_orders_reset_otp_attempts
  AFTER UPDATE OF delivery_partner_id ON public.grocery_orders
  FOR EACH ROW
  WHEN (OLD.delivery_partner_id IS DISTINCT FROM NEW.delivery_partner_id)
  EXECUTE FUNCTION public.grocery_reset_otp_attempts();

-- ---------------------------------------------------------------------------
-- 2. delivery_complete: verify the customer's permanent code with a lockout.
-- ---------------------------------------------------------------------------
DROP FUNCTION IF EXISTS public.delivery_complete(bigint, text, text);

CREATE OR REPLACE FUNCTION public.delivery_complete(
  p_order_id bigint,
  p_otp text,
  p_note text DEFAULT ''
) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
  v_order public.grocery_orders;
  v_store public.grocery_shops;
  v_partner_user uuid;
  v_expected text;
  v_attempts int;
  c_max_attempts constant int := 10;
BEGIN
  v_order := public.delivery_assert_assigned(p_order_id);
  IF v_order.status NOT IN ('OUT_FOR_DELIVERY', 'PACKED', 'DELIVERY_CONFIRMED') THEN
    RAISE EXCEPTION 'INVALID_STATE';
  END IF;

  SELECT delivery_code INTO v_expected
    FROM public.profiles WHERE id = v_order.customer_id;

  -- Lazily heal a missing code (e.g. a profile created before 071).
  IF v_expected IS NULL OR btrim(v_expected) = '' THEN
    UPDATE public.profiles
       SET delivery_code = lpad((floor(random() * 10000))::int::text, 4, '0')
     WHERE id = v_order.customer_id
    RETURNING delivery_code INTO v_expected;
  END IF;

  IF v_expected IS NULL OR btrim(v_expected) = '' THEN
    RETURN jsonb_build_object('error', 'OTP_NOT_AVAILABLE');
  END IF;

  IF p_otp IS NULL OR btrim(p_otp) <> v_expected THEN
    -- Persist the failed attempt (a normal RETURN commits it; RAISE would not).
    INSERT INTO public.grocery_delivery_details AS gdd (order_id, otp_attempts)
    VALUES (p_order_id, 1)
    ON CONFLICT (order_id) DO UPDATE
      SET otp_attempts = gdd.otp_attempts + 1;

    SELECT otp_attempts INTO v_attempts
      FROM public.grocery_delivery_details WHERE order_id = p_order_id;

    IF COALESCE(v_attempts, 0) >= c_max_attempts THEN
      RETURN jsonb_build_object('error', 'OTP_LOCKED');
    END IF;
    RETURN jsonb_build_object('error', 'INVALID_OTP',
                              'attempts_left', c_max_attempts - COALESCE(v_attempts, 0));
  END IF;

  SELECT * INTO v_store FROM public.grocery_shops WHERE id = v_order.store_id;

  INSERT INTO public.grocery_delivery_details (order_id, delivered_at, otp_attempts)
  VALUES (p_order_id, now(), 0)
  ON CONFLICT (order_id) DO UPDATE
    SET delivered_at = now(), failed_at = NULL, failure_reason = '', otp_attempts = 0;

  PERFORM public.grocery_record_history(p_order_id, v_order.status, 'DELIVERED', 'delivery',
    CASE WHEN COALESCE(p_note, '') = '' THEN 'Delivered by partner (code verified)' ELSE p_note END,
    auth.uid());

  UPDATE public.grocery_orders
     SET status = 'DELIVERED', updated_at = now()
   WHERE id = p_order_id;

  PERFORM public.grocery_notify('ORDER_DELIVERED', v_order.customer_id, p_order_id,
    'Delivered', 'Your order has been delivered.');
  PERFORM public.grocery_notify('ORDER_DELIVERED', v_store.store_owner_id, p_order_id,
    'Delivered', 'Order ' || COALESCE(v_order.order_no, '') || ' was delivered.');

  IF v_order.delivery_partner_id IS NOT NULL THEN
    SELECT user_id INTO v_partner_user FROM public.delivery_partners WHERE id = v_order.delivery_partner_id;
    PERFORM public.grocery_notify('ORDER_DELIVERED', v_partner_user, p_order_id,
      'Delivery completed', 'You delivered order ' || COALESCE(v_order.order_no, '') || '. Great job!');
  END IF;
  PERFORM public.grocery_notify('ORDER_DELIVERED',
    (SELECT id FROM auth.users WHERE email = '7398500509@onedistrict.app'), p_order_id,
    'Delivered', 'Order ' || COALESCE(v_order.order_no, '') || ' was delivered.');

  RETURN jsonb_build_object('order_id', p_order_id, 'status', 'DELIVERED');
END $$;

GRANT EXECUTE ON FUNCTION public.delivery_complete(bigint, text, text) TO authenticated;

DO $$ BEGIN
  RAISE NOTICE '072: delivery OTP attempt limit ready.';
END $$;
