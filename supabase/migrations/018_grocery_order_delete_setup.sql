-- ============================================================
-- ADMIN-ONLY ORDER DELETION (grocery module)
-- Run in Supabase SQL Editor. Safe to re-run.
--
-- Adds a DELETE policy on grocery_orders so that only the app
-- ADMIN (or the admin email) can permanently remove orders
-- (order received / completed / rejected / cancelled / failed...).
-- Store owners and customers cannot delete.
--
-- Order items, status history, delivery details and support
-- requests are removed automatically via ON DELETE CASCADE.
-- ============================================================

ALTER TABLE grocery_orders ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Admins can delete grocery orders" ON grocery_orders;
CREATE POLICY "Admins can delete grocery orders" ON grocery_orders
  FOR DELETE USING (
    auth.role() = 'authenticated' AND (
      auth.jwt() ->> 'is_admin' = 'true'
      OR auth.jwt() ->> 'email' = '7398500509@onedistrict.app'
    )
  );