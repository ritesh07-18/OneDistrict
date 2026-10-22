-- ===========================================================================
-- 070_grocery_delivery_otp.sql
--
-- Proof-of-delivery OTP for grocery orders.
--
--   1. Every order gets a random 4-digit OTP, generated on insert and stored
--      in its own table (`grocery_delivery_otp`). The table is reachable ONLY
--      through a SECURITY DEFINER RPC — it is never exposed on
--      `v_grocery_orders`/`grocery_orders`, so a delivery partner (who can read
--      their assigned order row) can never read the customer's OTP.
--   2. The customer (or the store owner / admin) can fetch the OTP with
--      `grocery_order_otp(order_id)` to show it on the tracking screen.
--   3. The delivery partner's `delivery_complete` now REQUIRES the matching
--      OTP before it will mark the order DELIVERED.
--
-- Partner-app contract:
--   rpc('delivery_complete', { p_order_id: <id>, p_otp: '<4 digits>', p_note: '' })
--   → { order_id, status: 'DELIVERED' }        on success
--   → error 'INVALID_OTP' / 'OTP_NOT_AVAILABLE' sent the OTP was wrong.
--
-- Apply: supabase db query --linked -f supabase/migrations/070_grocery_delivery_otp.sql
-- ===========================================================================

-- ---------------------------------------------------------------------------
-- 1. OTP store
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.grocery_delivery_otp (
  order_id     BIGINT PRIMARY KEY REFERENCES public.grocery_orders(id) ON DELETE CASCADE,
  otp          TEXT NOT NULL,
  created_at   TIMESTAMPTZ NOT NULL DEFAULT now(),
  verified_at  TIMESTAMPTZ,
  attempts     INT NOT NULL DEFAULT 0
);

ALTER TABLE public.grocery_delivery_otp ENABLE ROW LEVEL SECURITY;

-- No direct client access at all — reads/writes happen through RPCs (SECURITY
-- DEFINER) only. This is what keeps the OTP out of the partner's reach.
REVOKE ALL ON public.grocery_delivery_otp FROM PUBLIC, anon, authenticated;

-- ---------------------------------------------------------------------------
-- 2. Generate the OTP when an order is created.
--    SECURITY DEFINER so the insert bypasses the deny-all RLS above.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.grocery_create_delivery_otp() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
BEGIN
  INSERT INTO public.grocery_delivery_otp (order_id, otp)
  VALUES (NEW.id, lpad((floor(random() * 10000))::int::text, 4, '0'))
  ON CONFLICT (order_id) DO NOTHING;
  RETURN NEW;
END $$;

DROP TRIGGER IF EXISTS grocery_orders_create_otp ON public.grocery_orders;
CREATE TRIGGER grocery_orders_create_otp
  AFTER INSERT ON public.grocery_orders
  FOR EACH ROW EXECUTE FUNCTION public.grocery_create_delivery_otp();

-- Backfill orders placed before this migration that are still live.
INSERT INTO public.grocery_delivery_otp (order_id, otp)
SELECT o.id, lpad((floor(random() * 10000))::int::text, 4, '0')
FROM public.grocery_orders o
WHERE o.status NOT IN ('DELIVERED', 'DELIVERY_FAILED', 'CUSTOMER_CANCELLED', 'STORE_REJECTED')
  AND NOT EXISTS (SELECT 1 FROM public.grocery_delivery_otp x WHERE x.order_id = o.id);

-- ---------------------------------------------------------------------------
-- 3. Read the OTP (customer / store owner / admin only).
--    Returns NULL for anyone else, so the partner can never leak it.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.grocery_order_otp(p_order_id BIGINT)
RETURNS TEXT LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
  v_order RECORD;
  v_ok BOOLEAN := false;
  v_otp TEXT;
BEGIN
  SELECT * INTO v_order FROM public.grocery_orders WHERE id = p_order_id;
  IF v_order.id IS NULL THEN RETURN NULL; END IF;

  IF COALESCE(auth.jwt() ->> 'is_admin', 'false') = 'true'
     OR auth.jwt() ->> 'email' = '7398500509@onedistrict.app' THEN
    v_ok := true;
  ELSIF v_order.customer_id = auth.uid() THEN
    v_ok := true;
  ELSE
    SELECT EXISTS (
      SELECT 1 FROM public.grocery_shops s
      WHERE s.id = v_order.store_id AND s.store_owner_id = auth.uid()
    ) INTO v_ok;
  END IF;

  IF NOT COALESCE(v_ok, false) THEN RETURN NULL; END IF;

  SELECT otp INTO v_otp FROM public.grocery_delivery_otp WHERE order_id = p_order_id;
  RETURN v_otp;
END $$;

GRANT EXECUTE ON FUNCTION public.grocery_order_otp(BIGINT) TO authenticated;

-- ---------------------------------------------------------------------------
-- 4. delivery_complete now requires the OTP (replaces the 056 signature).
-- ---------------------------------------------------------------------------
DROP FUNCTION IF EXISTS public.delivery_complete(bigint, text);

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
BEGIN
  v_order := public.delivery_assert_assigned(p_order_id);
  IF v_order.status NOT IN ('OUT_FOR_DELIVERY', 'PACKED', 'DELIVERY_CONFIRMED') THEN
    RAISE EXCEPTION 'INVALID_STATE';
  END IF;

  SELECT otp INTO v_expected FROM public.grocery_delivery_otp WHERE order_id = p_order_id;
  IF v_expected IS NULL THEN RAISE EXCEPTION 'OTP_NOT_AVAILABLE'; END IF;
  IF p_otp IS NULL OR btrim(p_otp) <> v_expected THEN
    UPDATE public.grocery_delivery_otp
       SET attempts = attempts + 1
     WHERE order_id = p_order_id;
    RAISE EXCEPTION 'INVALID_OTP';
  END IF;

  SELECT * INTO v_store FROM public.grocery_shops WHERE id = v_order.store_id;

  INSERT INTO public.grocery_delivery_details (order_id, delivered_at)
  VALUES (p_order_id, now())
  ON CONFLICT (order_id) DO UPDATE SET delivered_at = now(), failed_at = NULL, failure_reason = '';

  UPDATE public.grocery_orders SET status = 'DELIVERED', updated_at = now()
    WHERE id = p_order_id;

  UPDATE public.grocery_delivery_otp SET verified_at = now() WHERE order_id = p_order_id;

  UPDATE public.delivery_partners SET availability = 'online', updated_at = now()
    WHERE id = v_order.delivery_partner_id;

  PERFORM public.grocery_record_history(p_order_id, v_order.status, 'DELIVERED', 'delivery',
    CASE WHEN COALESCE(p_note, '') = '' THEN 'Delivered by partner (OTP verified)' ELSE p_note END, auth.uid());

  PERFORM public.grocery_notify('ORDER_DELIVERED', v_order.customer_id, p_order_id,
    'Delivered', 'Your order has been delivered.');
  PERFORM public.grocery_notify('ORDER_DELIVERED', v_store.store_owner_id, p_order_id,
    'Delivered', 'Order ' || COALESCE(v_order.order_no, '') || ' was delivered.');

  IF v_order.delivery_partner_id IS NOT NULL THEN
    SELECT user_id INTO v_partner_user FROM public.delivery_partners WHERE id = v_order.delivery_partner_id;
    PERFORM public.grocery_notify('ORDER_DELIVERED', v_partner_user, p_order_id,
      'Delivery completed', 'You delivered order ' || COALESCE(v_order.order_no, '') || '. Great job!');
  END IF;
  PERFORM public.grocery_notify('ORDER_DELIVERED', (SELECT id FROM auth.users WHERE email = '7398500509@onedistrict.app'), p_order_id,
    'Delivered', 'Order ' || COALESCE(v_order.order_no, '') || ' was delivered.');

  RETURN jsonb_build_object('order_id', p_order_id, 'status', 'DELIVERED');
END $$;

GRANT EXECUTE ON FUNCTION public.delivery_complete(bigint, text, text) TO authenticated;

DO $$ BEGIN
  RAISE NOTICE '070: grocery delivery OTP ready.';
END $$;
