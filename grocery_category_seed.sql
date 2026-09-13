-- ============================================================
-- STANDARD GROCERY CATEGORIES (user-facing filter chips)
-- Run in Supabase SQL Editor. Safe to re-run.
--
-- Creates the standard category set (Dairy, Masala & Spices,
-- Oil & Ghee, ...) for EVERY store that currently has no
-- categories. Customers see these as category chips on the
-- storefront ("All / Dairy / Masala / Oil / ...") and can filter
-- products category-wise.
-- Stores that already have custom categories are left untouched.
-- New stores can also add the same set in-app from the owner
-- "Categories" screen via the wand (auto-awesome) button.
-- ============================================================

DO $$
DECLARE
  v_store BIGINT;
  v_count INT;
BEGIN
  FOR v_store IN SELECT id FROM grocery_shops ORDER BY id LOOP
    SELECT COUNT(*) INTO v_count FROM grocery_categories WHERE store_id = v_store;
    IF v_count = 0 THEN
      INSERT INTO grocery_categories (store_id, name, sort_order) VALUES
        (v_store, 'Essentials', 5),
        (v_store, 'Dairy Products & Eggs', 10),
        (v_store, 'Fresh Fruits & Vegetables', 20),
        (v_store, 'Masala & Spices', 30),
        (v_store, 'Oil & Ghee', 40),
        (v_store, 'Grains, Rice & Dal', 50),
        (v_store, 'Sugar, Salt & Staples', 60),
        (v_store, 'Beverages & Drinks', 70),
        (v_store, 'Snacks & Biscuits', 80),
        (v_store, 'Bakery & Breakfast', 90),
        (v_store, 'Personal Care', 100),
        (v_store, 'Household & Cleaning', 110);
    END IF;
  END LOOP;
END $$;