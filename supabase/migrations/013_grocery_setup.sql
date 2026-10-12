-- ============================================================
-- GROCERY MODULE SETUP
-- Run this entire file in your Supabase SQL Editor (Dashboard > SQL Editor).
-- Safe to re-run (CREATE TABLE IF NOT EXISTS).
--
-- Adds partner grocery shops and their product inventories to OneDistrict.
-- ============================================================

-- 1. GROCERY SHOPS (one row per partner shop)
CREATE TABLE IF NOT EXISTS grocery_shops (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  name TEXT NOT NULL,
  image_url TEXT DEFAULT '',
  location TEXT DEFAULT '',
  phone TEXT DEFAULT '',
  description TEXT DEFAULT '',
  is_active BOOLEAN DEFAULT true,
  created_at TIMESTAMPTZ DEFAULT now()
);

ALTER TABLE grocery_shops ENABLE ROW LEVEL SECURITY;

-- Shops are public: visible to everyone.
DROP POLICY IF EXISTS "Anyone can view grocery shops" ON grocery_shops;
CREATE POLICY "Anyone can view grocery shops" ON grocery_shops
  FOR SELECT USING (true);

-- Only admin can insert/update/delete shops.
DROP POLICY IF EXISTS "Admins can manage grocery shops" ON grocery_shops;
CREATE POLICY "Admins can manage grocery shops" ON grocery_shops
  FOR ALL USING (
    auth.role() = 'authenticated'
    AND (
      auth.jwt() ->> 'is_admin' = 'true'
      OR auth.jwt() ->> 'email' = '7398500509@onedistrict.app'
    )
  );

-- 2. GROCERY PRODUCTS (one row per product in a shop)
CREATE TABLE IF NOT EXISTS grocery_products (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  shop_id BIGINT REFERENCES grocery_shops(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  image_url TEXT DEFAULT '',
  price NUMERIC DEFAULT 0,
  unit TEXT DEFAULT '',
  description TEXT DEFAULT '',
  in_stock BOOLEAN DEFAULT true,
  sort_order INT DEFAULT 0,
  created_at TIMESTAMPTZ DEFAULT now()
);

ALTER TABLE grocery_products ENABLE ROW LEVEL SECURITY;

-- Products are public: visible to everyone.
DROP POLICY IF EXISTS "Anyone can view grocery products" ON grocery_products;
CREATE POLICY "Anyone can view grocery products" ON grocery_products
  FOR SELECT USING (true);

-- Only admin can insert/update/delete products.
DROP POLICY IF EXISTS "Admins can manage grocery products" ON grocery_products;
CREATE POLICY "Admins can manage grocery products" ON grocery_products
  FOR ALL USING (
    auth.role() = 'authenticated'
    AND (
      auth.jwt() ->> 'is_admin' = 'true'
      OR auth.jwt() ->> 'email' = '7398500509@onedistrict.app'
    )
  );

-- 3. Indexes for fast lookups
CREATE INDEX IF NOT EXISTS idx_grocery_products_shop_id ON grocery_products(shop_id);
CREATE INDEX IF NOT EXISTS idx_grocery_shops_active ON grocery_shops(is_active);

-- 4. SEED DATA: Sindhi Store with 28 realistic products
INSERT INTO grocery_shops (name, image_url, location, phone, description, is_active)
VALUES ('Sindhi Store', '', 'Main Market, Balrampur', '9876543210', 'Your trusted neighbourhood grocery store for daily essentials, grains, spices, snacks and household items.', true)
ON CONFLICT DO NOTHING;

-- Get the shop id (assumes Sindhi Store is the only shop)
DO $$
DECLARE
  shop_id BIGINT;
BEGIN
  SELECT id INTO shop_id FROM grocery_shops WHERE name = 'Sindhi Store' LIMIT 1;
  IF shop_id IS NULL THEN RETURN; END IF;

  INSERT INTO grocery_products (shop_id, name, image_url, price, unit, description, in_stock, sort_order) VALUES
    (shop_id, 'Wheat Atta (Aashirvaad)', '', 245, '5 kg', 'Chakki fresh whole wheat atta', true, 1),
    (shop_id, 'Basmati Rice', '', 180, '1 kg', 'Long grain premium basmati', true, 2),
    (shop_id, 'Mustard Oil', '', 120, '1 L', 'Kachi ghani mustard oil', true, 3),
    (shop_id, 'Toor Dal', '', 150, '1 kg', 'Premium arhar dal', true, 4),
    (shop_id, 'Sugar', '', 45, '1 kg', 'Fine grain sugar', true, 5),
    (shop_id, 'Tea Powder (Tata)', '', 130, '250 g', 'Strong blend tea', true, 6),
    (shop_id, 'Onion', '', 35, '1 kg', 'Fresh red onions', true, 7),
    (shop_id, 'Tomato', '', 40, '1 kg', 'Fresh ripe tomatoes', true, 8),
    (shop_id, 'Potato', '', 30, '1 kg', 'Fresh potatoes', true, 9),
    (shop_id, 'Paneer', '', 80, '250 g', 'Fresh homemade paneer', true, 10),
    (shop_id, 'Milk (Amul)', '', 28, '500 ml', 'Toned fresh milk', true, 11),
    (shop_id, 'Curd (Mother Dairy)', '', 35, '400 g', 'Fresh dahi', true, 12),
    (shop_id, 'Bread (Britannia)', '', 40, 'pack', 'Whole wheat bread', true, 13),
    (shop_id, 'Eggs', '', 90, 'dozen', 'Fresh country eggs', true, 14),
    (shop_id, 'Sunflower Oil', '', 135, '1 L', 'Refined sunflower oil', true, 15),
    (shop_id, 'Besan', '', 60, '500 g', 'Gram flour for pakoras and sweets', true, 16),
    (shop_id, 'Chana Dal', '', 70, '500 g', 'Split Bengal gram', true, 17),
    (shop_id, 'Turmeric Powder', '', 45, '200 g', 'Haldi powder', true, 18),
    (shop_id, 'Red Chilli Powder', '', 55, '200 g', 'Laal mirch powder', true, 19),
    (shop_id, 'Coriander Powder', '', 40, '200 g', 'Dhania powder', true, 20),
    (shop_id, 'Namkeen (Haldiram)', '', 50, '200 g', 'Crunchy namkeen mix', true, 21),
    (shop_id, 'Biscuits (Parle G)', '', 30, 'pack', 'Classic glucose biscuits', true, 22),
    (shop_id, 'Noodles (Maggi)', '', 14, 'pack', 'Instant noodles 2-min', true, 23),
    (shop_id, 'Detergent Powder (Surf)', '', 95, '1 kg', 'Surf Excel washing powder', true, 24),
    (shop_id, 'Toothpaste (Colgate)', '', 65, '150 g', 'Colgate MaxFresh toothpaste', true, 25),
    (shop_id, 'Cold Drink (Thums Up)', '', 20, '750 ml', 'Thums Up cola', true, 26),
    (shop_id, 'Cooking Salt', '', 25, '1 kg', 'Tata iodized salt', true, 27),
    (shop_id, 'Moong Dal', '', 110, '500 g', 'Washed moong dal', true, 28)
  ON CONFLICT DO NOTHING;
END $$;
