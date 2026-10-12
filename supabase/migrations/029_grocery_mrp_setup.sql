-- ============================================================
-- GROCERY MRP / DISCOUNT PRICE SUPPORT
-- ------------------------------------------------------------
-- Adds a second price to grocery products so the app can show
--     ₹<MRP> (struck through)   ₹<selling price>
-- i.e. the MRP the product is printed at, and the lower price the
-- store actually charges. The selling price stays in `price`, so
-- every existing calculation, cart, order and total keeps working
-- untouched — `mrp` is display-only.
--
-- `mrp` is NULLABLE on purpose:
--   NULL  -> no MRP on file, the app shows only the selling price
--   value -> shown struck through, but ONLY when mrp > price, so a
--            product sold at (or above) its MRP never renders a
--            bogus "discount".
--
-- Safe to re-run. Run this AFTER 014_grocery_ordering_setup.sql.
-- NOTE: this file redefines the grocery catalog trigger/function and
--       recreates v_grocery_catalog. If you later re-run
--       020_grocery_catalog_setup.sql, re-run this file afterwards.
-- ============================================================

-- ────────────────────────────────────────────────────────────
-- 1. grocery_products.mrp — the printed MRP (display only)
-- ────────────────────────────────────────────────────────────

ALTER TABLE grocery_products
  ADD COLUMN IF NOT EXISTS mrp NUMERIC;

COMMENT ON COLUMN grocery_products.mrp IS
  'Printed MRP of the product. Display-only: shown struck through when greater than price. NULL = no MRP on file.';

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint WHERE conname = 'chk_grocery_products_mrp_nonneg'
  ) THEN
    ALTER TABLE grocery_products
      ADD CONSTRAINT chk_grocery_products_mrp_nonneg
      CHECK (mrp IS NULL OR mrp >= 0);
  END IF;
END $$;

-- ────────────────────────────────────────────────────────────
-- 2. Order-item snapshots — keep the MRP that was on file when
--    the order was placed, so old orders still show the saving.
-- ────────────────────────────────────────────────────────────

ALTER TABLE grocery_order_items
  ADD COLUMN IF NOT EXISTS mrp_at_order NUMERIC(10,2),
  ADD COLUMN IF NOT EXISTS replacement_mrp NUMERIC(10,2);

-- Snapshot trigger. Runs BEFORE INSERT on every path that writes an
-- order line (grocery_place_order, grocery_customer_edit,
-- grocery_review_items, ...) so none of those RPCs need changing and
-- a future re-run of any of them cannot drop the column.
CREATE OR REPLACE FUNCTION fn_grocery_order_item_mrp()
RETURNS TRIGGER LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  IF NEW.product_id IS NOT NULL AND NEW.mrp_at_order IS NULL THEN
    SELECT mrp INTO NEW.mrp_at_order
      FROM grocery_products WHERE id = NEW.product_id;
  END IF;
  IF NEW.replacement_product_id IS NOT NULL AND NEW.replacement_mrp IS NULL THEN
    SELECT mrp INTO NEW.replacement_mrp
      FROM grocery_products WHERE id = NEW.replacement_product_id;
  END IF;
  RETURN NEW;
END $$;

DROP TRIGGER IF EXISTS trg_grocery_order_item_mrp ON grocery_order_items;
CREATE TRIGGER trg_grocery_order_item_mrp
  BEFORE INSERT ON grocery_order_items
  FOR EACH ROW EXECUTE FUNCTION fn_grocery_order_item_mrp();

-- Orders placed before this file ran have a NULL snapshot, because the
-- trigger only sees new rows. Fill them in from the product as it stands
-- now, so an order placed this morning still shows what it saved.
UPDATE grocery_order_items i
   SET mrp_at_order = p.mrp
  FROM grocery_products p
 WHERE i.product_id = p.id
   AND i.mrp_at_order IS NULL
   AND p.mrp IS NOT NULL;

-- v_grocery_order_items is what the app reads order lines through
-- (GroceryService.fetchOrder), so the snapshots have to be carried on it.
-- Replaced rather than recreated: the two new columns go on the end, which
-- is the only place CREATE OR REPLACE VIEW allows them, and replacing keeps
-- the existing grants. Nothing in the schema depends on this view.
CREATE OR REPLACE VIEW v_grocery_order_items AS
SELECT
  i.id, i.order_id, i.product_id, i.product_name, i.product_image, i.brand, i.unit,
  i.price_at_order, i.qty, i.line_total, i.availability,
  i.replacement_product_id, i.replacement_name, i.replacement_price,
  i.replacement_unit, i.replacement_qty, i.is_customer_approved, i.created_at,
  o.store_id, o.customer_id, o.status AS order_status,
  i.mrp_at_order, i.replacement_mrp
FROM grocery_order_items i
JOIN grocery_orders o ON o.id = i.order_id;

-- ────────────────────────────────────────────────────────────
-- 3. v_grocery_catalog — expose mrp + the computed saving.
--    The storefront reads products ONLY through this view
--    (GroceryService.fetchProducts), so without this the app is
--    blind to the new column. Recreated (not OR REPLACEd) so a
--    drifted column order in an older install cannot abort the run;
--    nothing in the schema depends on this view.
-- ────────────────────────────────────────────────────────────

DROP VIEW IF EXISTS v_grocery_catalog;

CREATE VIEW v_grocery_catalog AS
SELECT
  p.id, p.shop_id AS store_id, p.name, p.image_url, p.price, p.unit, p.description,
  p.brand, p.is_available, p.is_hidden, p.in_stock, p.sort_order, p.created_at, p.updated_at,
  p.category_id, c.name AS category_name, c.sort_order AS category_sort,
  p.subcategory_id, s.name AS subcategory_name,
  p.mrp,
  -- Rounded "X% off" figure, or NULL when there is no real discount.
  CASE
    WHEN p.mrp IS NOT NULL AND p.mrp > p.price AND p.mrp > 0
      THEN ROUND(((p.mrp - p.price) / p.mrp) * 100, 1)
    ELSE NULL
  END AS discount_percent
FROM grocery_products p
LEFT JOIN grocery_categories c ON c.id = p.category_id
LEFT JOIN grocery_subcategories s ON s.id = p.subcategory_id
WHERE p.is_hidden = false AND p.is_available = true;

GRANT SELECT ON v_grocery_catalog TO anon, authenticated;

-- ────────────────────────────────────────────────────────────
-- 4. Global catalog — carry an MRP hint so a vendor adding a new
--    product gets both figures prefilled from the suggestion tap.
-- ────────────────────────────────────────────────────────────

ALTER TABLE grocery_catalog_items
  ADD COLUMN IF NOT EXISTS suggested_mrp NUMERIC;

CREATE OR REPLACE FUNCTION fn_sync_grocery_catalog()
RETURNS TRIGGER LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  INSERT INTO grocery_catalog_items (name, name_key, suggested_price, suggested_mrp, unit, brand)
  VALUES (NEW.name, lower(btrim(NEW.name)), COALESCE(NEW.price, 0), NEW.mrp, NEW.unit, NEW.brand)
  ON CONFLICT (name_key) DO UPDATE SET
    suggested_price = CASE
      WHEN grocery_catalog_items.suggested_price = 0 THEN EXCLUDED.suggested_price
      ELSE LEAST(grocery_catalog_items.suggested_price, EXCLUDED.suggested_price)
    END,
    -- MRP is a fixed printed value, not a "lowest wins" number, so the
    -- first one on file is kept and only filled in when still unknown.
    suggested_mrp = COALESCE(grocery_catalog_items.suggested_mrp, EXCLUDED.suggested_mrp),
    unit = COALESCE(NULLIF(grocery_catalog_items.unit, ''), EXCLUDED.unit),
    brand = COALESCE(NULLIF(grocery_catalog_items.brand, ''), EXCLUDED.brand),
    updated_at = now();
  RETURN NEW;
END $$;

DROP TRIGGER IF EXISTS trg_sync_grocery_catalog ON grocery_products;
CREATE TRIGGER trg_sync_grocery_catalog
  AFTER INSERT OR UPDATE OF name, price, mrp, unit, brand ON grocery_products
  FOR EACH ROW EXECUTE FUNCTION fn_sync_grocery_catalog();

-- Pull the MRP through for every product already in the catalogue.
UPDATE grocery_catalog_items c
   SET suggested_mrp = s.mrp
  FROM (
    SELECT DISTINCT ON (lower(btrim(name))) lower(btrim(name)) AS name_key, mrp
      FROM grocery_products
     WHERE mrp IS NOT NULL
     ORDER BY lower(btrim(name)), created_at, id
  ) s
 WHERE s.name_key = c.name_key
   AND c.suggested_mrp IS NULL;

-- ────────────────────────────────────────────────────────────
-- 5. Summary
-- ────────────────────────────────────────────────────────────
DO $$
DECLARE
  v_total BIGINT;
  v_with_mrp BIGINT;
  v_discounted BIGINT;
BEGIN
  SELECT count(*) INTO v_total FROM grocery_products;
  SELECT count(*) INTO v_with_mrp FROM grocery_products WHERE mrp IS NOT NULL;
  SELECT count(*) INTO v_discounted FROM grocery_products WHERE mrp > price;

  RAISE NOTICE 'MRP support ready.';
  RAISE NOTICE '  products total            : %', v_total;
  RAISE NOTICE '  with an MRP on file       : %', v_with_mrp;
  RAISE NOTICE '  showing a struck MRP      : %', v_discounted;
  RAISE NOTICE '  MRP set but not below price: %', v_with_mrp - v_discounted;
END $$;
