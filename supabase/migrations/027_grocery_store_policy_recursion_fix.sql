-- ════════════════════════════════════════════════════════════
-- FIX: grocery_shops RLS infinite recursion (SQLSTATE 42P17)
--
-- The "Admins can manage grocery shops" policy's WITH CHECK clause
-- contained a self-referencing subquery:
--
--   store_owner_id = (SELECT store_owner_id FROM grocery_shops ...)
--
-- An RLS policy on a table may NOT query the same table: on UPDATE/INSERT
-- Postgres re-evaluates policies for that inner SELECT, triggering
-- "infinite recursion detected in policy for relation grocery_shops".
-- Symptom: store edits fail client-side with "Something went wrong".
--
-- Recreate the policy with a plain, non-recursive check on both
-- USING and WITH CHECK.
-- ════════════════════════════════════════════════════════════

DROP POLICY IF EXISTS "Admins can manage grocery shops" ON grocery_shops;

CREATE POLICY "Admins can manage grocery shops" ON grocery_shops
  FOR ALL
  USING (
    auth.role() = 'authenticated' AND (
      auth.jwt() ->> 'is_admin' = 'true'
      OR auth.jwt() ->> 'email' = '7398500509@onedistrict.app'
      OR auth.uid() = store_owner_id
    )
  )
  WITH CHECK (
    auth.role() = 'authenticated' AND (
      auth.jwt() ->> 'is_admin' = 'true'
      OR auth.jwt() ->> 'email' = '7398500509@onedistrict.app'
      OR auth.uid() = store_owner_id
    )
  );

-- Sanity: dump the new policy clauses.
SELECT policyname, cmd, qual, with_check
FROM pg_policies
WHERE tablename = 'grocery_shops';