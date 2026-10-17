-- ===========================================================================
-- 063_grocery_settlement_schema.sql
--
-- TRANSACTIONS & SETTLEMENT — schema, config, per-order ledger + refresh.
--
-- Money model (product-owner approved): "Option B"
--   * By default the customer is billed the printed MRP value of the goods.
--     When the customer applies the OneDistrict SPECIAL DISCOUNT the app
--     (selling) price is billed instead.
--   * The STORE always earns the app (selling) price of the goods it supplies.
--   * The COMPANY keeps the gap between what the customer paid for goods and
--     what the store earns (can be negative when the special discount is on).
--   * Delivery: the customer pays `delivery_charge`; the delivery partner earns
--     `delivery_partner_payout_for(order)`; the company keeps the difference.
--   * Gateway (Razorpay) fee = gateway_fee_pct% of the customer total, borne by
--     the COMPANY by default (config `gateway_fee_bearer`).
--   * Company net = company_goods_share + company_delivery_share - gateway_fee.
--
-- Worked example (delivery_charge 40, partner tier 28, gateway 2.5%):
--   no discount  : goods MRP 500, app 450 -> company goods 50, delivery 12,
--                  customer total 540, gateway 13.50 -> company net 48.50
--   special on   : goods app 450         -> company goods  0, delivery 12,
--                  customer total 490, gateway 12.25 -> company net -0.25
--
-- This migration is ADDITIVE + IDEMPOTENT:
--   1. config keys (gateway fee, store commission, COD toggle).
--   2. new grocery_orders columns: mrp_subtotal, product_collected,
--      special_discount_applied.
--   3. `store_payouts` ledger (weekly Mon..Sun, paid following Wed, with an
--      explicit admin APPROVAL step).
--   4. `grocery_settlement_entries` — one financial snapshot per order.
--   5. `grocery_settlement_refresh(order)` + an AFTER INSERT/UPDATE trigger so
--      every order write keeps its snapshot in sync.
--
-- Apply: supabase db query --linked -f supabase/migrations/063_grocery_settlement_schema.sql
-- ===========================================================================

-- ---------------------------------------------------------------------------
-- 1. Configuration
-- ---------------------------------------------------------------------------
INSERT INTO public.grocery_config (key, value, description)
SELECT 'gateway_fee_pct', '2.5', 'Payment-gateway (Razorpay) fee as a percentage of the customer total'
WHERE NOT EXISTS (SELECT 1 FROM public.grocery_config WHERE key = 'gateway_fee_pct');

INSERT INTO public.grocery_config (key, value, description)
SELECT 'gateway_fee_bearer', 'company', 'Who absorbs the gateway fee: company | store | partner'
WHERE NOT EXISTS (SELECT 1 FROM public.grocery_config WHERE key = 'gateway_fee_bearer');

INSERT INTO public.grocery_config (key, value, description)
SELECT 'store_commission_pct', '0', 'Company commission on the store goods share (0 = store keeps full selling price)'
WHERE NOT EXISTS (SELECT 1 FROM public.grocery_config WHERE key = 'store_commission_pct');

INSERT INTO public.grocery_config (key, value, description)
SELECT 'cod_enabled', 'true', 'Allow Cash-on-Delivery at checkout (admin toggle)'
WHERE NOT EXISTS (SELECT 1 FROM public.grocery_config WHERE key = 'cod_enabled');

-- Option-B cutover marker. Orders placed before this instant were billed the
-- discounted (app) price under the old model; orders after it follow Option B
-- (MRP by default). Captured once and never overwritten, so re-running this
-- migration cannot relabel post-cutover orders.
INSERT INTO public.grocery_config (key, value, description)
SELECT 'settlement_option_b_cutover', now()::text,
       'Timestamp Option B went live; earlier orders were billed the discounted price'
WHERE NOT EXISTS (SELECT 1 FROM public.grocery_config WHERE key = 'settlement_option_b_cutover');

-- ---------------------------------------------------------------------------
-- 2. New order columns (snapshot the Option-B figures at order time)
-- ---------------------------------------------------------------------------
ALTER TABLE public.grocery_orders
  ADD COLUMN IF NOT EXISTS mrp_subtotal            numeric(12,2) NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS product_collected      numeric(12,2) NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS special_discount_applied boolean      NOT NULL DEFAULT false;

COMMENT ON COLUMN public.grocery_orders.mrp_subtotal IS
  'Goods value at printed MRP (pre OneDistrict discount).';
COMMENT ON COLUMN public.grocery_orders.product_collected IS
  'What the customer pays for goods only (MRP by default; app price when special_discount_applied).';
COMMENT ON COLUMN public.grocery_orders.special_discount_applied IS
  'True when the OneDistrict special discount was applied (customer billed the app price).';

-- Backfill existing rows. Orders placed before the Option-B cutover were always
-- billed the discounted (app) price, so they are marked as special-discount
-- orders — the refresh below then derives product_collected from the selling
-- subtotal, which is exactly what those customers were charged.
UPDATE public.grocery_orders o
   SET mrp_subtotal = COALESCE(NULLIF(o.subtotal, 0), o.total),
       product_collected = o.subtotal,
       special_discount_applied = true
 WHERE o.created_at < (SELECT value::timestamptz FROM public.grocery_config
                        WHERE key = 'settlement_option_b_cutover')
   AND (o.product_collected = 0 OR o.special_discount_applied = false);

-- ---------------------------------------------------------------------------
-- 3. Store payout ledger (mirrors delivery_payouts; adds an approval step)
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.store_payouts (
  id                    bigint GENERATED BY DEFAULT AS IDENTITY PRIMARY KEY,
  store_id              bigint NOT NULL REFERENCES public.grocery_shops(id) ON DELETE CASCADE,
  period_start          date   NOT NULL,
  period_end            date   NOT NULL,
  scheduled_payout_date date   NOT NULL,
  order_count           int    NOT NULL DEFAULT 0,
  goods_amount          numeric(12,2) NOT NULL DEFAULT 0,
  adjustment            numeric(12,2) NOT NULL DEFAULT 0,
  total_amount          numeric(12,2) NOT NULL DEFAULT 0,
  status                text   NOT NULL DEFAULT 'pending',  -- pending | approved | paid | cancelled
  approved_at           timestamptz,
  approved_by           uuid,
  paid_at               timestamptz,
  paid_by               uuid,
  notes                 text NOT NULL DEFAULT '',
  created_at            timestamptz NOT NULL DEFAULT now(),
  updated_at            timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT store_payouts_cycle_uniq UNIQUE (store_id, period_start, period_end),
  CONSTRAINT store_payouts_status_chk CHECK (status IN ('pending', 'approved', 'paid', 'cancelled'))
);

CREATE INDEX IF NOT EXISTS idx_store_payouts_store
  ON public.store_payouts (store_id, scheduled_payout_date DESC);
CREATE INDEX IF NOT EXISTS idx_store_payouts_status
  ON public.store_payouts (status, scheduled_payout_date DESC);

-- ---------------------------------------------------------------------------
-- 4. Per-order settlement ledger
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.grocery_settlement_entries (
  id                     bigint GENERATED BY DEFAULT AS IDENTITY PRIMARY KEY,
  order_id               bigint NOT NULL REFERENCES public.grocery_orders(id) ON DELETE CASCADE,
  order_no               text NOT NULL DEFAULT '',
  store_id               bigint REFERENCES public.grocery_shops(id) ON DELETE SET NULL,
  delivery_partner_id    bigint REFERENCES public.delivery_partners(id) ON DELETE SET NULL,
  order_status           text NOT NULL DEFAULT '',
  payment_method         text NOT NULL DEFAULT '',
  payment_status         text NOT NULL DEFAULT '',
  special_discount_applied boolean NOT NULL DEFAULT false,
  mrp_goods              numeric(12,2) NOT NULL DEFAULT 0,
  app_goods              numeric(12,2) NOT NULL DEFAULT 0,
  product_discount       numeric(12,2) NOT NULL DEFAULT 0,
  delivery_discount      numeric(12,2) NOT NULL DEFAULT 0,
  product_collected      numeric(12,2) NOT NULL DEFAULT 0,
  delivery_collected     numeric(12,2) NOT NULL DEFAULT 0,
  customer_total         numeric(12,2) NOT NULL DEFAULT 0,
  store_goods_share      numeric(12,2) NOT NULL DEFAULT 0,
  partner_payout         numeric(12,2) NOT NULL DEFAULT 0,
  company_goods_share    numeric(12,2) NOT NULL DEFAULT 0,
  company_delivery_share numeric(12,2) NOT NULL DEFAULT 0,
  gateway_fee            numeric(12,2) NOT NULL DEFAULT 0,
  gateway_fee_bearer     text NOT NULL DEFAULT 'company',
  company_net            numeric(12,2) NOT NULL DEFAULT 0,
  is_settleable          boolean NOT NULL DEFAULT false,
  store_payout_id        bigint REFERENCES public.store_payouts(id) ON DELETE SET NULL,
  created_at             timestamptz NOT NULL DEFAULT now(),
  updated_at             timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT grocery_settlement_entries_order_uniq UNIQUE (order_id)
);

CREATE INDEX IF NOT EXISTS idx_settlement_store
  ON public.grocery_settlement_entries (store_id, order_status);
CREATE INDEX IF NOT EXISTS idx_settlement_partner
  ON public.grocery_settlement_entries (delivery_partner_id, order_status);
CREATE INDEX IF NOT EXISTS idx_settlement_payout
  ON public.grocery_settlement_entries (store_payout_id);
CREATE INDEX IF NOT EXISTS idx_settlement_status
  ON public.grocery_settlement_entries (order_status, is_settleable);

-- ---------------------------------------------------------------------------
-- 5. Refresh one order's settlement snapshot
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.grocery_settlement_refresh(p_order_id bigint)
RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $fn$
DECLARE
  v_order        RECORD;
  v_app_goods    numeric := 0;
  v_mrp_goods    numeric := 0;
  v_app_sum      numeric := 0;
  v_mrp_sum      numeric := 0;
  v_special      boolean := false;
  v_product_coll numeric := 0;
  v_delivery_c   numeric := 0;
  v_customer_tot numeric := 0;
  v_store_share  numeric := 0;
  v_partner_pay  numeric := 0;
  v_company_g    numeric := 0;
  v_company_d    numeric := 0;
  v_gw_pct       numeric := 0;
  v_gw_bearer    text := 'company';
  v_gw_fee       numeric := 0;
  v_company_net  numeric := 0;
  v_settleable   boolean := false;
  v_commission   numeric := 0;
BEGIN
  IF p_order_id IS NULL THEN RETURN; END IF;

  SELECT * INTO v_order FROM public.grocery_orders WHERE id = p_order_id;
  IF v_order.id IS NULL THEN RETURN; END IF;

  -- Goods value from the surviving lines (available or replaced), mirroring
  -- how the order total is built. Uses the MRP snapshotted on the line.
  SELECT
    COALESCE(SUM(
      CASE WHEN i.availability = 'replaced'
           THEN COALESCE(i.replacement_price, i.price_at_order, 0)
                * COALESCE(i.replacement_qty, i.qty, 0)
           ELSE COALESCE(i.price_at_order, 0) * COALESCE(i.qty, 0) END), 0),
    COALESCE(SUM(
      GREATEST(
        CASE WHEN i.availability = 'replaced'
             THEN COALESCE(i.replacement_mrp, 0)
             ELSE COALESCE(i.mrp_at_order, 0) END,
        CASE WHEN i.availability = 'replaced'
             THEN COALESCE(i.replacement_price, i.price_at_order, 0)
             ELSE COALESCE(i.price_at_order, 0) END
      ) * CASE WHEN i.availability = 'replaced'
               THEN COALESCE(i.replacement_qty, i.qty, 0)
               ELSE COALESCE(i.qty, 0) END), 0)
    INTO v_app_sum, v_mrp_sum
    FROM public.grocery_order_items i
   WHERE i.order_id = p_order_id
     AND i.availability IN ('available', 'replaced');

  v_app_goods := round(v_app_sum, 2);
  v_mrp_goods := round(v_mrp_sum, 2);
  v_special   := COALESCE(v_order.special_discount_applied, false);

  v_product_coll := CASE WHEN v_special THEN v_app_goods ELSE v_mrp_goods END;
  v_delivery_c   := round(COALESCE(v_order.delivery_charge, 0)
                          - COALESCE(v_order.delivery_discount, 0), 2);
  IF v_delivery_c < 0 THEN v_delivery_c := 0; END IF;
  v_customer_tot := round(v_product_coll - COALESCE(v_order.product_discount, 0)
                          + v_delivery_c, 2);
  IF v_customer_tot < 0 THEN v_customer_tot := 0; END IF;

  -- Store earns the app-price goods less the company commission.
  v_commission  := COALESCE((SELECT value::numeric FROM public.grocery_config
                              WHERE key = 'store_commission_pct'), 0);
  v_store_share := round(v_app_goods * (1 - v_commission / 100.0), 2);

  v_partner_pay := CASE WHEN v_order.delivery_partner_id IS NULL THEN 0
                        ELSE COALESCE(public.delivery_partner_payout_for(p_order_id), 0) END;

  v_company_g := round((v_product_coll - COALESCE(v_order.product_discount, 0)) - v_store_share, 2);
  v_company_d := round(v_delivery_c - v_partner_pay, 2);

  v_gw_pct    := COALESCE((SELECT value::numeric FROM public.grocery_config
                            WHERE key = 'gateway_fee_pct'), 0);
  v_gw_bearer := COALESCE((SELECT value FROM public.grocery_config
                            WHERE key = 'gateway_fee_bearer'), 'company');
  v_gw_fee    := CASE WHEN COALESCE(v_order.payment_method, '') = 'online'
                      THEN round(v_customer_tot * v_gw_pct / 100.0, 2)
                      ELSE 0 END;

  -- Only the company bears the gateway fee by default. If the bearer is the
  -- store or partner, subtract it from their share instead.
  IF v_gw_bearer = 'store' THEN
    v_store_share := round(v_store_share - v_gw_fee, 2);
  ELSIF v_gw_bearer = 'partner' THEN
    v_partner_pay := round(v_partner_pay - v_gw_fee, 2);
  END IF;

  v_company_net := round(v_company_g + v_company_d
                         - CASE WHEN v_gw_bearer = 'company' THEN v_gw_fee ELSE 0 END, 2);

  v_settleable := v_order.status IN ('DELIVERED');

  INSERT INTO public.grocery_settlement_entries (
    order_id, order_no, store_id, delivery_partner_id, order_status,
    payment_method, payment_status, special_discount_applied,
    mrp_goods, app_goods, product_discount, delivery_discount,
    product_collected, delivery_collected, customer_total,
    store_goods_share, partner_payout, company_goods_share, company_delivery_share,
    gateway_fee, gateway_fee_bearer, company_net, is_settleable, updated_at
  ) VALUES (
    p_order_id, COALESCE(v_order.order_no, ''), v_order.store_id, v_order.delivery_partner_id,
    COALESCE(v_order.status, ''), COALESCE(v_order.payment_method, ''),
    COALESCE(v_order.payment_status, ''), v_special,
    v_mrp_goods, v_app_goods, COALESCE(v_order.product_discount, 0),
    COALESCE(v_order.delivery_discount, 0),
    v_product_coll, v_delivery_c, v_customer_tot,
    v_store_share, v_partner_pay, v_company_g, v_company_d,
    v_gw_fee, v_gw_bearer, v_company_net, v_settleable, now()
  )
  ON CONFLICT (order_id) DO UPDATE SET
    order_no = EXCLUDED.order_no,
    store_id = EXCLUDED.store_id,
    delivery_partner_id = EXCLUDED.delivery_partner_id,
    order_status = EXCLUDED.order_status,
    payment_method = EXCLUDED.payment_method,
    payment_status = EXCLUDED.payment_status,
    special_discount_applied = EXCLUDED.special_discount_applied,
    mrp_goods = EXCLUDED.mrp_goods,
    app_goods = EXCLUDED.app_goods,
    product_discount = EXCLUDED.product_discount,
    delivery_discount = EXCLUDED.delivery_discount,
    product_collected = EXCLUDED.product_collected,
    delivery_collected = EXCLUDED.delivery_collected,
    customer_total = EXCLUDED.customer_total,
    store_goods_share = EXCLUDED.store_goods_share,
    partner_payout = EXCLUDED.partner_payout,
    company_goods_share = EXCLUDED.company_goods_share,
    company_delivery_share = EXCLUDED.company_delivery_share,
    gateway_fee = EXCLUDED.gateway_fee,
    gateway_fee_bearer = EXCLUDED.gateway_fee_bearer,
    company_net = EXCLUDED.company_net,
    is_settleable = EXCLUDED.is_settleable,
    updated_at = now();

  -- Keep the order's own snapshot columns aligned (product_collected is what
  -- the invoice/UI reads). Guard against a trigger loop by only writing when
  -- the value actually changes.
  IF v_order.product_collected IS DISTINCT FROM v_product_coll
     OR v_order.mrp_subtotal IS DISTINCT FROM v_mrp_goods
     OR COALESCE(v_order.special_discount_applied, false) IS DISTINCT FROM v_special THEN
    UPDATE public.grocery_orders
       SET product_collected = v_product_coll,
           mrp_subtotal = v_mrp_goods,
           special_discount_applied = v_special
     WHERE id = p_order_id;
  END IF;
END $fn$;

-- Internal helper only.
REVOKE ALL ON FUNCTION public.grocery_settlement_refresh(bigint) FROM PUBLIC;

-- Trigger that keeps the snapshot fresh on every order write. The nested
-- UPDATE issued by the refresh runs the trigger again, but the guard above
-- makes the second pass a no-op (values already match), so this terminates.
CREATE OR REPLACE FUNCTION public.fn_grocery_order_settlement_sync()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $fn$
BEGIN
  PERFORM public.grocery_settlement_refresh(NEW.id);
  RETURN NEW;
END $fn$;

DROP TRIGGER IF EXISTS trg_grocery_order_settlement_sync ON public.grocery_orders;
CREATE TRIGGER trg_grocery_order_settlement_sync
  AFTER INSERT OR UPDATE ON public.grocery_orders
  FOR EACH ROW EXECUTE FUNCTION public.fn_grocery_order_settlement_sync();

-- ---------------------------------------------------------------------------
-- 6. RLS
-- ---------------------------------------------------------------------------
ALTER TABLE public.grocery_settlement_entries ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.store_payouts ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "settlement_admin_all" ON public.grocery_settlement_entries;
CREATE POLICY "settlement_admin_all" ON public.grocery_settlement_entries
  FOR ALL USING (public.is_admin()) WITH CHECK (public.is_admin());

DROP POLICY IF EXISTS "settlement_store_read" ON public.grocery_settlement_entries;
CREATE POLICY "settlement_store_read" ON public.grocery_settlement_entries
  FOR SELECT USING (
    store_id IN (SELECT id FROM public.grocery_shops WHERE store_owner_id = auth.uid())
  );

DROP POLICY IF EXISTS "store_payouts_admin_all" ON public.store_payouts;
CREATE POLICY "store_payouts_admin_all" ON public.store_payouts
  FOR ALL USING (public.is_admin()) WITH CHECK (public.is_admin());

DROP POLICY IF EXISTS "store_payouts_store_read" ON public.store_payouts;
CREATE POLICY "store_payouts_store_read" ON public.store_payouts
  FOR SELECT USING (
    store_id IN (SELECT id FROM public.grocery_shops WHERE store_owner_id = auth.uid())
  );

-- ---------------------------------------------------------------------------
-- 7. Backfill every existing order's snapshot
-- ---------------------------------------------------------------------------
DO $$
DECLARE o record;
BEGIN
  FOR o IN SELECT id FROM public.grocery_orders LOOP
    PERFORM public.grocery_settlement_refresh(o.id);
  END LOOP;
END $$;

DO $$ BEGIN
  RAISE NOTICE '063: grocery settlement schema + per-order ledger ready.';
END $$;
