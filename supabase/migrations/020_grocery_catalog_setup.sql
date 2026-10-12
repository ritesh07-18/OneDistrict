-- ============================================================
-- GLOBAL PRODUCT CATALOG (cross-store suggestions)
-- Run in Supabase SQL Editor. Safe to re-run.
--
-- A single global registry of every product name ever added by
-- ANY vendor/store. When a vendor adds a product, the app shows
-- suggestions from this catalog, so items that exist in one shop
-- (e.g. from the Chandan Excel import) can be picked instantly by
-- other vendors too.
-- The catalog is kept in sync automatically via a trigger on
-- grocery_products (insert/update), so new + renamed items appear
-- in suggestions with zero extra app code.
-- ============================================================

CREATE TABLE IF NOT EXISTS grocery_catalog_items (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  name TEXT NOT NULL,
  name_key TEXT NOT NULL UNIQUE,          -- lower(btrim(name)) for dedupe
  suggested_price NUMERIC DEFAULT 0,      -- lowest known price (MRP hint)
  unit TEXT DEFAULT '',
  brand TEXT DEFAULT '',
  created_at TIMESTAMPTZ DEFAULT now(),
  updated_at TIMESTAMPTZ DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_grocery_catalog_name ON grocery_catalog_items(name);

-- Public read (anyone can use suggestions). No direct writes: the
-- table is only mutated by the sync trigger (SECURITY DEFINER) and
-- the initial seed below.
ALTER TABLE grocery_catalog_items ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Anyone can read grocery catalog" ON grocery_catalog_items;
CREATE POLICY "Anyone can read grocery catalog" ON grocery_catalog_items
  FOR SELECT USING (true);

-- Sync trigger: keep catalog in sync with grocery_products.
CREATE OR REPLACE FUNCTION fn_sync_grocery_catalog()
RETURNS TRIGGER LANGUAGE plpgsql SECURITY DEFINER AS $$
BEGIN
  INSERT INTO grocery_catalog_items (name, name_key, suggested_price, unit, brand)
  VALUES (NEW.name, lower(btrim(NEW.name)), COALESCE(NEW.price, 0), NEW.unit, NEW.brand)
  ON CONFLICT (name_key) DO UPDATE SET
    suggested_price = CASE
      WHEN grocery_catalog_items.suggested_price = 0 THEN EXCLUDED.suggested_price
      ELSE LEAST(grocery_catalog_items.suggested_price, EXCLUDED.suggested_price)
    END,
    unit = COALESCE(NULLIF(grocery_catalog_items.unit, ''), EXCLUDED.unit),
    brand = COALESCE(NULLIF(grocery_catalog_items.brand, ''), EXCLUDED.brand),
    updated_at = now();
  RETURN NEW;
END $$;

DROP TRIGGER IF EXISTS trg_sync_grocery_catalog ON grocery_products;
CREATE TRIGGER trg_sync_grocery_catalog
  AFTER INSERT OR UPDATE OF name, price, unit, brand ON grocery_products
  FOR EACH ROW EXECUTE FUNCTION fn_sync_grocery_catalog();

-- Seed the catalog with every product currently in any store.
-- One representative row per normalized name; the unit/brand come
-- from whichever shop carries it (first by created_at).
INSERT INTO grocery_catalog_items (name, name_key, suggested_price, unit, brand)
SELECT DISTINCT ON (name_key)
  name,
  lower(btrim(name)) AS name_key,
  COALESCE(price, 0),
  unit,
  brand
FROM grocery_products
ORDER BY name_key, created_at, id
ON CONFLICT (name_key) DO NOTHING;