-- ============================================================
-- GROCERY PRICING · GST · PURCHASE COST · TAX INVOICE  (043)
--
-- Blinkit-style, GST-INCLUSIVE pricing.
--   * The price the customer sees (`grocery_products.price`) already INCLUDES
--     GST. Nothing the customer pays changes — the tax is broken out of the
--     line total, not added on top:
--         taxable_value = round(line_total / (1 + gst_rate/100), 2)
--         tax_amount    = line_total - taxable_value
--         cgst = round(tax_amount/2, 2) ; sgst = tax_amount - cgst
--   * GST rate + HSN are per product (`grocery_products.gst_rate/hsn_code`).
--   * Purchase cost (`grocery_products.cost_price`) is INTERNAL — it is never
--     exposed to customers (not on the catalog view nor on order items).
--     Margin reporting joins order lines back to the live product cost.
--   * Tax is snapshotted on the order line and its breakdown is persisted on
--     the order so an invoice can always be reproduced.
--
-- ADDITIVE + IDEMPOTENT. Safe to re-run. Does not alter existing money
-- totals (subtotal / delivery / discount / total) — GST is inclusive.
--
-- Implementation note: instead of re-creating every order-writing RPC
-- (place_order, customer_edit, review_items, customer_confirm), the tax is
-- derived by triggers on `grocery_order_items` (mirroring how 029 snapshots
-- MRP). Any path that writes a line therefore keeps the order's tax in sync
-- for free, and a future re-run of any RPC cannot drop it.
--
-- Apply: supabase db query --linked -f supabase/migrations/043_grocery_pricing_gst_invoice.sql
-- ============================================================

-- ---------------------------------------------------------------------------
-- 1. Product pricing: GST rate, HSN code, purchase cost (internal)
-- ---------------------------------------------------------------------------
ALTER TABLE public.grocery_products
  ADD COLUMN IF NOT EXISTS gst_rate   numeric(5,2)  NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS hsn_code   text          NOT NULL DEFAULT '',
  ADD COLUMN IF NOT EXISTS cost_price numeric(10,2) NOT NULL DEFAULT 0;

COMMENT ON COLUMN public.grocery_products.gst_rate IS
  'GST percentage that is already INCLUDED in `price` (e.g. 0, 5, 12, 18, 28).';
COMMENT ON COLUMN public.grocery_products.hsn_code IS
  'HSN / SAC code printed on the tax invoice.';
COMMENT ON COLUMN public.grocery_products.cost_price IS
  'Purchase/landed cost per unit. INTERNAL ONLY — never exposed to customers.';

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint WHERE conname = 'chk_grocery_products_gst_rate'
  ) THEN
    ALTER TABLE public.grocery_products
      ADD CONSTRAINT chk_grocery_products_gst_rate
      CHECK (gst_rate >= 0 AND gst_rate <= 50);
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint WHERE conname = 'chk_grocery_products_cost_nonneg'
  ) THEN
    ALTER TABLE public.grocery_products
      ADD CONSTRAINT chk_grocery_products_cost_nonneg
      CHECK (cost_price >= 0);
  END IF;
END $$;

-- ---------------------------------------------------------------------------
-- 2. Seller identity for the invoice
-- ---------------------------------------------------------------------------
ALTER TABLE public.grocery_shops
  ADD COLUMN IF NOT EXISTS gstin text NOT NULL DEFAULT '';

COMMENT ON COLUMN public.grocery_shops.gstin IS
  'Seller GSTIN printed on the tax invoice (optional until registered).';

-- ---------------------------------------------------------------------------
-- 3. Order-line snapshots + persisted tax breakdown
--    (customer-safe; these ARE shown on the invoice)
-- ---------------------------------------------------------------------------
ALTER TABLE public.grocery_order_items
  ADD COLUMN IF NOT EXISTS gst_rate      numeric(5,2)  NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS hsn_code      text          NOT NULL DEFAULT '',
  ADD COLUMN IF NOT EXISTS taxable_value numeric(10,2) NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS tax_amount    numeric(10,2) NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS cgst_amount   numeric(10,2) NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS sgst_amount   numeric(10,2) NOT NULL DEFAULT 0;

-- Persisted, customer-safe tax totals on the order.
ALTER TABLE public.grocery_orders
  ADD COLUMN IF NOT EXISTS tax_total  numeric(10,2) NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS cgst_total numeric(10,2) NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS sgst_total numeric(10,2) NOT NULL DEFAULT 0;

-- Snapshot the GST rate + HSN at order time (BEFORE INSERT), exactly like the
-- MRP snapshot in 029, so a later product edit cannot rewrite history.
CREATE OR REPLACE FUNCTION public.fn_grocery_order_item_gst()
RETURNS TRIGGER LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $fn$
DECLARE
  v_rate numeric;
  v_hsn  text;
BEGIN
  IF NEW.product_id IS NOT NULL THEN
    SELECT gst_rate, hsn_code INTO v_rate, v_hsn
      FROM public.grocery_products WHERE id = NEW.product_id;
    IF FOUND THEN
      NEW.gst_rate := COALESCE(v_rate, 0);
      NEW.hsn_code := COALESCE(v_hsn, '');
    END IF;
  END IF;
  RETURN NEW;
END $fn$;

DROP TRIGGER IF EXISTS trg_grocery_order_item_gst ON public.grocery_order_items;
CREATE TRIGGER trg_grocery_order_item_gst
  BEFORE INSERT ON public.grocery_order_items
  FOR EACH ROW EXECUTE FUNCTION public.fn_grocery_order_item_gst();

-- ---------------------------------------------------------------------------
-- 4. The tax engine: recompute an order's inclusive-GST breakdown from its
--    current lines, then persist line + order columns.
--
--    Only 'available' and 'replaced' lines carry money — this matches exactly
--    how grocery_customer_confirm builds `subtotal`, so tax and subtotal can
--    never disagree.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.grocery_recompute_order_tax(p_order_id bigint)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $fn$
DECLARE
  r          RECORD;
  v_line     numeric;
  v_rate     numeric;
  v_taxable  numeric;
  v_tax      numeric;
  v_cgst     numeric;
  v_sgst     numeric;
  v_tt       numeric := 0;
  v_cc       numeric := 0;
  v_ss       numeric := 0;
BEGIN
  IF p_order_id IS NULL THEN RETURN; END IF;

  FOR r IN
    SELECT id, availability, price_at_order, qty, replacement_price, replacement_qty, gst_rate
      FROM public.grocery_order_items
     WHERE order_id = p_order_id
  LOOP
    v_rate := COALESCE(r.gst_rate, 0);

    IF r.availability = 'replaced' THEN
      v_line := round(COALESCE(r.replacement_price, r.price_at_order, 0)
                     * COALESCE(r.replacement_qty, r.qty, 0), 2);
    ELSIF r.availability = 'available' THEN
      v_line := round(COALESCE(r.price_at_order, 0) * COALESCE(r.qty, 0), 2);
    ELSE
      v_line := 0;
    END IF;

    IF v_line > 0 AND v_rate > 0 THEN
      v_taxable := round(v_line / (1 + v_rate / 100.0), 2);
      v_tax     := round(v_line - v_taxable, 2);
      v_cgst    := round(v_tax / 2.0, 2);
      v_sgst    := round(v_tax - v_cgst, 2);
    ELSE
      v_taxable := round(v_line, 2);
      v_tax := 0; v_cgst := 0; v_sgst := 0;
    END IF;

    UPDATE public.grocery_order_items
       SET taxable_value = v_taxable,
           tax_amount    = v_tax,
           cgst_amount   = v_cgst,
           sgst_amount   = v_sgst
     WHERE id = r.id;

    v_tt := v_tt + v_tax;
    v_cc := v_cc + v_cgst;
    v_ss := v_ss + v_sgst;
  END LOOP;

  UPDATE public.grocery_orders
     SET tax_total  = round(v_tt, 2),
         cgst_total = round(v_cc, 2),
         sgst_total = round(v_ss, 2)
   WHERE id = p_order_id;
END $fn$;

-- Internal helper only — never callable by a client.
REVOKE ALL ON FUNCTION public.grocery_recompute_order_tax(bigint) FROM PUBLIC;

-- Keep every order's tax in sync whenever its lines change. The nested UPDATEs
-- issued by grocery_recompute_order_tax run at trigger depth > 1 and are
-- skipped, so there is no recursion.
CREATE OR REPLACE FUNCTION public.fn_grocery_order_item_tax_sync()
RETURNS TRIGGER LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $fn$
BEGIN
  IF pg_trigger_depth() > 1 THEN
    RETURN COALESCE(NEW, OLD);
  END IF;
  PERFORM public.grocery_recompute_order_tax(COALESCE(NEW.order_id, OLD.order_id));
  RETURN COALESCE(NEW, OLD);
END $fn$;

DROP TRIGGER IF EXISTS trg_grocery_order_item_tax_sync ON public.grocery_order_items;
CREATE TRIGGER trg_grocery_order_item_tax_sync
  AFTER INSERT OR UPDATE OR DELETE ON public.grocery_order_items
  FOR EACH ROW EXECUTE FUNCTION public.fn_grocery_order_item_tax_sync();

-- Backfill existing orders so invoices for orders placed before this migration
-- still carry a breakdown (uses the rate snapshotted from the live product).
UPDATE public.grocery_order_items i
   SET gst_rate = p.gst_rate,
       hsn_code = COALESCE(p.hsn_code, '')
  FROM public.grocery_products p
 WHERE i.product_id = p.id
   AND i.gst_rate = 0
   AND p.gst_rate > 0;

DO $$
DECLARE o record;
BEGIN
  FOR o IN SELECT id FROM public.grocery_orders LOOP
    PERFORM public.grocery_recompute_order_tax(o.id);
  END LOOP;
END $$;

-- ---------------------------------------------------------------------------
-- 5. Views — expose the customer-safe fields the app needs to render the
--    checkout breakdown and the tax invoice. (cost_price is deliberately
--    omitted everywhere.)
-- ---------------------------------------------------------------------------

-- Catalog: the storefront reads products through this view, so the GST rate
-- must ride along for the cart/checkout GST preview.
DROP VIEW IF EXISTS public.v_grocery_catalog;
CREATE VIEW public.v_grocery_catalog
WITH (security_invoker = true) AS
SELECT
  p.id, p.shop_id AS store_id, p.name, p.image_url, p.price, p.unit, p.description,
  p.brand, p.is_available, p.is_hidden, p.in_stock, p.sort_order, p.created_at, p.updated_at,
  p.category_id, c.name AS category_name, c.sort_order AS category_sort,
  p.subcategory_id, s.name AS subcategory_name,
  p.mrp,
  CASE
    WHEN p.mrp IS NOT NULL AND p.mrp > p.price AND p.mrp > 0
      THEN ROUND(((p.mrp - p.price) / p.mrp) * 100, 1)
    ELSE NULL
  END AS discount_percent,
  p.gst_rate
FROM public.grocery_products p
LEFT JOIN public.grocery_categories c ON c.id = p.category_id
LEFT JOIN public.grocery_subcategories s ON s.id = p.subcategory_id
WHERE p.is_hidden = false AND p.is_available = true;

GRANT SELECT ON public.v_grocery_catalog TO anon, authenticated;

-- Order items: append the snapshot + breakdown columns.
CREATE OR REPLACE VIEW public.v_grocery_order_items
WITH (security_invoker = true) AS
SELECT
  i.id, i.order_id, i.product_id, i.product_name, i.product_image, i.brand, i.unit,
  i.price_at_order, i.qty, i.line_total, i.availability,
  i.replacement_product_id, i.replacement_name, i.replacement_price,
  i.replacement_unit, i.replacement_qty, i.is_customer_approved, i.created_at,
  o.store_id, o.customer_id, o.status AS order_status,
  i.mrp_at_order, i.replacement_mrp,
  i.gst_rate, i.hsn_code, i.taxable_value, i.tax_amount, i.cgst_amount, i.sgst_amount
FROM public.grocery_order_items i
JOIN public.grocery_orders o ON o.id = i.order_id;

-- Orders: append the persisted tax totals.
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
       o.discount_total
FROM public.grocery_orders o
JOIN public.grocery_shops st ON st.id = o.store_id
LEFT JOIN LATERAL (
  SELECT COALESCE(p.name, ''::text) AS user_metadata_name
  FROM public.profiles p
  WHERE p.id = o.customer_id
) u ON true
LEFT JOIN public.grocery_delivery_details dd ON dd.order_id = o.id;

-- ---------------------------------------------------------------------------
-- 6. Seller invoice profile (safe fields only — no cost, no auth internals).
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.grocery_store_invoice_profile(p_store_id bigint)
RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $fn$
  SELECT jsonb_build_object(
    'store_id', s.id,
    'name', s.name,
    'location', COALESCE(s.location, ''),
    'phone', COALESCE(s.phone, ''),
    'gstin', COALESCE(s.gstin, '')
  )
  FROM public.grocery_shops s
  WHERE s.id = p_store_id;
$fn$;

GRANT EXECUTE ON FUNCTION public.grocery_store_invoice_profile(bigint) TO anon, authenticated;

-- ---------------------------------------------------------------------------
-- 7. Margin / profit report (ADMIN ONLY).
--    Revenue is what the customer paid (GST-inclusive); cost is the live
--    product cost applied to the effective ordered quantity; the collected GST
--    is a liability, so margin = revenue - GST - cost.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.grocery_margin_report(
  p_from timestamptz DEFAULT NULL,
  p_to   timestamptz DEFAULT NULL
) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = ''
AS $fn$
DECLARE
  v_from timestamptz := COALESCE(p_from, now() - interval '30 days');
  v_to   timestamptz := COALESCE(p_to, now());
BEGIN
  IF NOT public.promo_is_admin() THEN RAISE EXCEPTION 'NOT_ADMIN'; END IF;

  RETURN (
    SELECT jsonb_build_object(
      'orders',        count(*),
      'revenue',       COALESCE(round(sum(o.total), 2), 0),
      'gst_collected', COALESCE(round(sum(o.tax_total), 2), 0),
      'cost',          COALESCE(round(sum(c.cost), 2), 0),
      -- GST collected is a liability, not profit, so margin is net of tax.
      'gross_margin',  COALESCE(round(sum(o.total) - sum(o.tax_total) - sum(c.cost), 2), 0),
      'delivery_collected', COALESCE(round(sum(o.delivery_charge), 2), 0),
      'discounts',     COALESCE(round(sum(o.discount_total), 2), 0)
    )
    FROM public.grocery_orders o
    LEFT JOIN LATERAL (
      SELECT SUM(
        COALESCE(p.cost_price, 0) *
        CASE WHEN i.availability = 'replaced'
             THEN COALESCE(i.replacement_qty, i.qty)
             ELSE i.qty END
      ) AS cost
      FROM public.grocery_order_items i
      LEFT JOIN public.grocery_products p
        ON p.id = CASE WHEN i.availability = 'replaced'
                       THEN COALESCE(i.replacement_product_id, i.product_id)
                       ELSE i.product_id END
      WHERE i.order_id = o.id
        AND i.availability IN ('available', 'replaced')
    ) c ON true
    WHERE o.status NOT IN ('CUSTOMER_CANCELLED', 'STORE_REJECTED', 'AWAITING_PAYMENT')
      AND o.created_at >= v_from
      AND o.created_at <  v_to
  );
END $fn$;

GRANT EXECUTE ON FUNCTION public.grocery_margin_report(timestamptz, timestamptz) TO authenticated;

-- ---------------------------------------------------------------------------
-- 8. Summary
-- ---------------------------------------------------------------------------
DO $$
DECLARE
  v_products bigint;
  v_rated bigint;
  v_orders bigint;
BEGIN
  SELECT count(*) INTO v_products FROM public.grocery_products;
  SELECT count(*) INTO v_rated    FROM public.grocery_products WHERE gst_rate > 0;
  SELECT count(*) INTO v_orders   FROM public.grocery_orders;

  RAISE NOTICE 'GST / pricing support ready.';
  RAISE NOTICE '  products total       : %', v_products;
  RAISE NOTICE '  products with GST    : %', v_rated;
  RAISE NOTICE '  orders backfilled    : %', v_orders;
END $$;

-- Done.
