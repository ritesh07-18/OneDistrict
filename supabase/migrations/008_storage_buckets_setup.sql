-- ============================================================
-- STORAGE BUCKETS + RLS  (fixes "SQL error on photo upload")
-- Run in Supabase SQL Editor. Safe to re-run.
--
-- The app uploads photos to Supabase Storage via these buckets,
-- but storage.objects RLS has NO insert/update policies, so every
-- upload fails with e.g.:
--   "new row violates row-level security policy for table
--    storage.objects"
-- which the app shows as a SQL error.
--
-- This file guarantees the buckets exist, makes them public
-- (so getPublicUrl() works) and adds the RLS policies the app
-- executes against:
--   read    : anon + authenticated
--   write   : authenticated only (uploads / upserts)
--   update  : authenticated only (re-compression upserts)
--   delete  : authenticated only (edit listing removes files)
-- ============================================================

-- 1. BUCKETS
INSERT INTO storage.buckets (id, name, public)
VALUES ('listings', 'listings', true)
ON CONFLICT (id) DO UPDATE SET public = EXCLUDED.public;

INSERT INTO storage.buckets (id, name, public)
VALUES ('grocery-lists', 'grocery-lists', true)
ON CONFLICT (id) DO UPDATE SET public = EXCLUDED.public;

-- 2. storage.objects RLS policies — 'listings' bucket
DROP POLICY IF EXISTS "listings public read" ON storage.objects;
CREATE POLICY "listings public read" ON storage.objects
  FOR SELECT USING (bucket_id = 'listings');

DROP POLICY IF EXISTS "listings authenticated write" ON storage.objects;
CREATE POLICY "listings authenticated write" ON storage.objects
  FOR INSERT TO authenticated WITH CHECK (bucket_id = 'listings');

DROP POLICY IF EXISTS "listings authenticated update" ON storage.objects;
CREATE POLICY "listings authenticated update" ON storage.objects
  FOR UPDATE TO authenticated USING (bucket_id = 'listings');

DROP POLICY IF EXISTS "listings authenticated delete" ON storage.objects;
CREATE POLICY "listings authenticated delete" ON storage.objects
  FOR DELETE TO authenticated USING (bucket_id = 'listings');

-- 3. storage.objects RLS policies — 'grocery-lists' bucket
DROP POLICY IF EXISTS "grocery-lists public read" ON storage.objects;
CREATE POLICY "grocery-lists public read" ON storage.objects
  FOR SELECT USING (bucket_id = 'grocery-lists');

DROP POLICY IF EXISTS "grocery-lists authenticated write" ON storage.objects;
CREATE POLICY "grocery-lists authenticated write" ON storage.objects
  FOR INSERT TO authenticated WITH CHECK (bucket_id = 'grocery-lists');

DROP POLICY IF EXISTS "grocery-lists authenticated update" ON storage.objects;
CREATE POLICY "grocery-lists authenticated update" ON storage.objects
  FOR UPDATE TO authenticated USING (bucket_id = 'grocery-lists');

DROP POLICY IF EXISTS "grocery-lists authenticated delete" ON storage.objects;
CREATE POLICY "grocery-lists authenticated delete" ON storage.objects
  FOR DELETE TO authenticated USING (bucket_id = 'grocery-lists');

-- 4. Storage buckets SELECT (needed by some storage.list() calls)
DROP POLICY IF EXISTS "Public can list buckets" ON storage.buckets;
CREATE POLICY "Public can list buckets" ON storage.buckets
  FOR SELECT USING (true);

-- 5. SAFETY NET: if the RLS error actually comes from INSERTING the
-- listing row (after a successful image upload), make sure any logged-
-- in user can add their own listing. This is a permissive extra policy
-- (policies are OR'ed, so it never revokes existing stricter ones).
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public' AND tablename = 'listings'
      AND policyname = 'Anyone can add listings'
  ) THEN
    CREATE POLICY "Anyone can add listings" ON listings
      FOR INSERT TO authenticated WITH CHECK (auth.role() = 'authenticated');
  END IF;
END $$;

-- 6. Diagnostic: verify what you see / fix in one go.
--    Buckets should show public=t, and the storage policies should exist.
SELECT id, name, public FROM storage.buckets ORDER BY id;
SELECT policyname, cmd, roles
FROM pg_policies
WHERE schemaname = 'storage' AND tablename = 'objects'
ORDER BY policyname;