-- ============================================================
-- ADMIN: DELETE SHOPPING LIST REQUESTS
-- Run this in the Supabase SQL Editor. Safe to re-run.
--
-- The Shopping Lists screens (store owner + admin) let users work
-- with customer uploaded lists. Deleting a list is a destructive
-- action and must be limited to admins ONLY — enforced here at the
-- database layer via RLS, not just hidden in the UI.
--
-- Store owners / normal users get a 403 from this DELETE policy,
-- so even a crafted client request cannot remove a list.
-- ============================================================

-- Revoke any blanket delete nobody may have added.
DROP POLICY IF EXISTS "Users can delete their own list requests" ON public.grocery_list_requests;

-- Admin-only delete (admin claim on the JWT or the owner e-mail).
-- The app client deletes WITH RETURNING and treats "0 rows deleted" as a
-- failure, so a mis-scoped/missing policy can never masquerade as success.
DROP POLICY IF EXISTS "Admin delete list requests" ON public.grocery_list_requests;
CREATE POLICY "Admin delete list requests" ON public.grocery_list_requests
  FOR DELETE TO authenticated
  USING (
    auth.jwt() ->> 'is_admin' = 'true'
    OR auth.jwt() ->> 'email' = '7398500509@onedistrict.app'
  );

-- Quick check: list all policies on the table.
SELECT policyname, cmd, roles, qual
  FROM pg_policies
 WHERE schemaname = 'public' AND tablename = 'grocery_list_requests'
 ORDER BY cmd;