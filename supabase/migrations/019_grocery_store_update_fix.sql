-- ============================================================
-- FIX: store open/close time changes not saving
-- Run in Supabase SQL Editor. Safe to re-run.
--
-- The store edit screen saves opening/closing time by writing
-- grocery_shops.opening_hours / closing_hours. If those columns
-- are missing the UPDATE fails and the save silently does nothing.
--
-- This file:
--   1. Guarantees the hours columns exist.
--   2. Guarantees store_owner_id exists.
--   3. Recreates the grocery_shops manage policy so the store
--      OWNER (or admin) can update their shop. This matters if
--      013_grocery_setup.sql was ever re-run afterwards, because that
--      base script recreates the policy as admin-ONLY (dropping the
--      owner branch) which blocks owner saves with an RLS error.
-- ============================================================

-- 1. Columns
ALTER TABLE grocery_shops
  ADD COLUMN IF NOT EXISTS opening_hours TEXT DEFAULT '',
  ADD COLUMN IF NOT EXISTS closing_hours TEXT DEFAULT '',
  ADD COLUMN IF NOT EXISTS store_owner_id UUID REFERENCES auth.users(id);

-- 2. Manage policy: admin OR the store's owner
ALTER TABLE grocery_shops ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Anyone can view grocery shops" ON grocery_shops;
CREATE POLICY "Anyone can view grocery shops" ON grocery_shops
  FOR SELECT USING (true);

DROP POLICY IF EXISTS "Admins can manage grocery shops" ON grocery_shops;
CREATE POLICY "Admins can manage grocery shops" ON grocery_shops
  FOR ALL USING (
    auth.role() = 'authenticated' AND (
      auth.jwt() ->> 'is_admin' = 'true'
      OR auth.jwt() ->> 'email' = '7398500509@onedistrict.app'
      OR auth.uid() = store_owner_id
    )
  );

-- 3. Quick verification (should return 1 row per shop, col name = 't')
SELECT id, name,
       opening_hours IS NOT NULL AND closing_hours IS NOT NULL AS has_hours_cols
FROM grocery_shops
ORDER BY id;