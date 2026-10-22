-- ===========================================================================
-- 071_grocery_per_user_delivery_code.sql
--
-- Per-user, Rapido-style delivery code (replaces the per-order OTP from 070).
--
--   1. Every profile gets ONE fixed 4-digit `delivery_code`. It is generated
--      automatically for existing profiles and for every new sign-up.
--   2. The customer shares this same code with the delivery partner every
--      time; there is no code to send per order.
--   3. `delivery_complete` now verifies the entered code against the order
--      customer's stored code before marking the order DELIVERED.
--   4. The 070 per-order table/trigger/reader are removed.
--
-- Security: `profiles` RLS only ever exposes a user's OWN row, so a delivery
-- partner can never read another user's delivery code.
--
-- Partner-app contract (unchanged shape):
--   rpc('delivery_complete', { p_order_id: <id>, p_otp: '<4 digits>', p_note: '' })
--   → { order_id, status: 'DELIVERED' }        on success
--   → error 'INVALID_OTP' / 'OTP_NOT_AVAILABLE' when the code is wrong/missing.
--
-- Apply: supabase db query --linked -f supabase/migrations/071_grocery_per_user_delivery_code.sql
-- ===========================================================================

-- ---------------------------------------------------------------------------
-- 1. Per-user delivery code on `profiles`.
-- ---------------------------------------------------------------------------
ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS delivery_code TEXT;

ALTER TABLE public.profiles
  ALTER COLUMN delivery_code
  SET DEFAULT lpad((floor(random() * 10000))::int::text, 4, '0');

-- Backfill everyone that does not have a code yet.
UPDATE public.profiles
   SET delivery_code = lpad((floor(random() * 10000))::int::text, 4, '0')
 WHERE delivery_code IS NULL OR btrim(delivery_code) = '';

-- Guarantee a code even when the column is inserted/updated explicitly NULL.
CREATE OR REPLACE FUNCTION public.profiles_ensure_delivery_code()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = ''
AS $$
BEGIN
  IF NEW.delivery_code IS NULL OR btrim(NEW.delivery_code) = '' THEN
    NEW.delivery_code := lpad((floor(random() * 10000))::int::text, 4, '0');
  END IF;
  RETURN NEW;
END $$;

DROP TRIGGER IF EXISTS profiles_ensure_delivery_code ON public.profiles;
CREATE TRIGGER profiles_ensure_delivery_code
  BEFORE INSERT OR UPDATE ON public.profiles
  FOR EACH ROW EXECUTE FUNCTION public.profiles_ensure_delivery_code();

-- ---------------------------------------------------------------------------
-- 2. Read the customer's code for an order (customer / store owner / admin).
--    Kept under the same name so the customer app does not change.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.grocery_order_otp(p_order_id BIGINT)
RETURNS TEXT
LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
DECLARE
  v_order    public.grocery_orders;
  v_store    public.grocery_shops;
  v_allowed  boolean := false;
  v_code     text;
BEGIN
  SELECT * INTO v_order FROM public.grocery_orders WHERE id = p_order_id;
  IF NOT FOUND THEN RETURN NULL; END IF;

  IF auth.uid() IS NOT NULL AND v_order.customer_id = auth.uid() THEN
    v_allowed := true;
  END IF;

  IF NOT v_allowed THEN
    SELECT * INTO v_store FROM public.grocery_shops WHERE id = v_order.store_id;
    IF v_store.store_owner_id = auth.uid() THEN
      v_allowed := true;
    END IF;
  END IF;

  IF NOT v_allowed THEN
    IF (auth.jwt() ->> 'is_admin') = 'true'
       OR (auth.jwt() ->> 'email') = '7398500509@onedistrict.app' THEN
      v_allowed := true;
    END IF;
  END IF;

  IF NOT v_allowed THEN RETURN NULL; END IF;

  SELECT delivery_code INTO v_code
    FROM public.profiles WHERE id = v_order.customer_id;
  RETURN v_code;
END $$;

GRANT EXECUTE ON FUNCTION public.grocery_order_otp(BIGINT) TO authenticated;

-- ---------------------------------------------------------------------------
-- 3. delivery_complete verifies against the customer's fixed per-user code.
-- ---------------------------------------------------------------------------
DROP FUNCTION IF EXISTS public.delivery_complete(bigint, text, text);

CREATE OR REPLACE FUNCTION public.delivery_complete(
  p_order_id bigint,
  p_otp text,
  p_note text DEFAULT ''
) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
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

  SELECT delivery_code INTO v_expected
    FROM public.profiles WHERE id = v_order.customer_id;

  IF v_expected IS NULL OR btrim(v_expected) = '' THEN
    RAISE EXCEPTION 'OTP_NOT_AVAILABLE';
  END IF;
  IF p_otp IS NULL OR btrim(p_otp) <> v_expected THEN
    RAISE EXCEPTION 'INVALID_OTP';
  END IF;

  SELECT * INTO v_store FROM public.grocery_shops WHERE id = v_order.store_id;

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

-- ---------------------------------------------------------------------------
-- 4. Remove the 070 per-order OTP machinery.
-- ---------------------------------------------------------------------------
DROP TRIGGER IF EXISTS grocery_orders_create_otp ON public.grocery_orders;
DROP FUNCTION IF EXISTS public.grocery_create_delivery_otp();
DROP TABLE IF EXISTS public.grocery_delivery_otp;

DO $$ BEGIN
  RAISE NOTICE '071: per-user grocery delivery code ready.';
END $$;
