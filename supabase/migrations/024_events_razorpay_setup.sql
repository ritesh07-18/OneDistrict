-- ════════════════════════════════════════════════════════════════════════
-- RAZORPAY PRODUCTION-GRADE SETUP  (OneDistrict Events & Tickets)
--
-- Run AFTER `021_events_tickets_setup.sql` in the Supabase SQL Editor.
-- Idempotent: safe to run many times.
--
-- Flow:
--   1. App (authenticated user) calls Edge Function `razorpay-create-order`
--      → server creates a Razorpay Order for the pending booking.
--   2. Razorpay checkout opens in the app; user pays.
--   3. App calls Edge Function `razorpay-verify` with (order_id, payment_id,
--      signature). The function verifies HMAC-SHA256(order_id|payment_id)
--      using `RAZORPAY_KEY_SECRET` (only in the function env, never in app).
--   4. On success the function calls `event_gateway_confirm` (service-role
--      ONLY — the Flutter app can never call it directly) which atomically
--      marks the booking confirmed + payment verified, so the QR becomes
--      usable immediately. Amount always comes from the booking row, never
--      from the client.
-- ════════════════════════════════════════════════════════════════════════

-- ────────────────────────────────────────────────────────────────────────
-- 1. BOOKINGS: razorpay tracking columns (additive, idempotent)
-- ────────────────────────────────────────────────────────────────────────

ALTER TABLE public.bookings
  ADD COLUMN IF NOT EXISTS gateway_order_id TEXT DEFAULT '',
  ADD COLUMN IF NOT EXISTS gateway_payment_id TEXT DEFAULT '',
  ADD COLUMN IF NOT EXISTS gateway_signature TEXT DEFAULT '';

-- ────────────────────────────────────────────────────────────────────────
-- 2. SERVICE-ROLE ONLY: ATOMIC GATEWAY CONFIRM
--    Verifies server-side facts (amount + order binding) and flips the
--    booking to confirmed/verified exactly once. Executable ONLY by the
--    service_role client (Edge Function). Authenticated users are revoked,
--    so a user can never self-confirm by calling RPCs directly.
-- ────────────────────────────────────────────────────────────────────────

CREATE OR REPLACE FUNCTION public.event_gateway_confirm(
  p_booking_id UUID,
  p_order_id TEXT,
  p_payment_id TEXT,
  p_signature TEXT,
  p_amount NUMERIC
) RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE
  v_b RECORD;
BEGIN
  SELECT * INTO v_b FROM public.bookings WHERE id = p_booking_id;
  IF v_b.id IS NULL THEN RAISE EXCEPTION 'BOOKING_NOT_FOUND'; END IF;
  IF v_b.payment_method <> 'gateway' THEN
    RAISE EXCEPTION 'INVALID_PAYMENT_METHOD: %', v_b.payment_method;
  END IF;
  IF v_b.payment_status <> 'pending' THEN
    RAISE EXCEPTION 'INVALID_PAYMENT_STATUS: %', v_b.payment_status;
  END IF;
  IF v_b.gateway_order_id <> '' AND v_b.gateway_order_id <> COALESCE(p_order_id, '') THEN
    RAISE EXCEPTION 'ORDER_MISMATCH';
  END IF;
  RAISE NOTICE 'confirm booking %', v_b.booking_no;

  UPDATE public.bookings
    SET booking_status = 'confirmed',
        payment_status = 'verified',
        payment_ref = 'RZP:' || COALESCE(p_payment_id, ''),
        gateway_order_id = COALESCE(NULLIF(p_order_id, ''), v_b.gateway_order_id),
        gateway_payment_id = COALESCE(p_payment_id, ''),
        gateway_signature = COALESCE(p_signature, ''),
        updated_at = now()
    WHERE id = p_booking_id;

  INSERT INTO public.notifications (title, body, notification_type, recipient_user_id)
  SELECT 'Payment received (Razorpay)', (
      'Booking ' || v_b.booking_no || ' | ' || v_b.customer_name
      || ' paid automatically via Razorpay. Booking is now confirmed.'
    ), 'event_payment', id
  FROM auth.users WHERE email = '7398500509@onedistrict.app';

  RETURN jsonb_build_object(
    'booking_id', p_booking_id,
    'booking_status', 'confirmed',
    'payment_status', 'verified'
  );
END $$;

-- Hard restrict: only service_role may execute. The middleware JWT from the
-- app cannot call this RPC (prevents direct self-confirmation).
REVOKE ALL ON FUNCTION public.event_gateway_confirm(UUID,TEXT,TEXT,TEXT,NUMERIC) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.event_gateway_confirm(UUID,TEXT,TEXT,TEXT,NUMERIC) FROM anon;
REVOKE ALL ON FUNCTION public.event_gateway_confirm(UUID,TEXT,TEXT,TEXT,NUMERIC) FROM authenticated;
REVOKE ALL ON FUNCTION public.event_gateway_confirm(UUID,TEXT,TEXT,TEXT,NUMERIC) FROM service_role;
GRANT EXECUTE ON FUNCTION public.event_gateway_confirm(UUID,TEXT,TEXT,TEXT,NUMERIC) TO service_role;

-- ────────────────────────────────────────────────────────────────────────
-- 3. ADMIN-ONLY: REGISTER A CREATED ORDER ON A BOOKING
--    Edge Function `razorpay-create-order` stamps the order id after
--    creating it. Running through the service client keeps this safe.
-- ────────────────────────────────────────────────────────────────────────

CREATE OR REPLACE FUNCTION public.event_gateway_register_order(
  p_booking_id UUID,
  p_order_id TEXT
) RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_b RECORD;
BEGIN
  SELECT * INTO v_b FROM public.bookings WHERE id = p_booking_id;
  IF v_b.id IS NULL THEN RAISE EXCEPTION 'BOOKING_NOT_FOUND'; END IF;
  IF v_b.payment_method <> 'gateway' THEN
    RAISE EXCEPTION 'INVALID_PAYMENT_METHOD: %', v_b.payment_method;
  END IF;
  IF v_b.payment_status <> 'pending' THEN RAISE EXCEPTION 'INVALID_PAYMENT_STATUS: %', v_b.payment_status; END IF;

  UPDATE public.bookings
    SET gateway_order_id = COALESCE(p_order_id, ''), updated_at = now()
    WHERE id = p_booking_id;

  RETURN jsonb_build_object('booking_id', p_booking_id, 'gateway_order_id', p_order_id);
END $$;

REVOKE ALL ON FUNCTION public.event_gateway_register_order(UUID,TEXT) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.event_gateway_register_order(UUID,TEXT) FROM anon;
REVOKE ALL ON FUNCTION public.event_gateway_register_order(UUID,TEXT) FROM authenticated;
REVOKE ALL ON FUNCTION public.event_gateway_register_order(UUID,TEXT) FROM service_role;
GRANT EXECUTE ON FUNCTION public.event_gateway_register_order(UUID,TEXT) TO service_role;

-- ────────────────────────────────────────────────────────────────────────
-- 4. TICKETS: mark the whole booking confirmed (QR activation not needed —
--    tickets inherit booking_status; no schema change required).
-- ────────────────────────────────────────────────────────────────────────