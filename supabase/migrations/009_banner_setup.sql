-- ============================================================
-- BANNER SYSTEM SETUP  (run in Supabase SQL Editor, safe to re-run)
--
-- Makes the Admin Panel's Banner Manager the single source of truth for
-- Home Screen banners. The Home Screen reads active banners from the
-- `banners` table; there is no hardcoded banner list in the app.
--
-- Columns (all already exist; kept for compatibility):
--   id         BIGINT identity primary key
--   image_url  TEXT NOT NULL   public Supabase storage URL
--   title      TEXT DEFAULT '' (optional label, managed by admin)
--   link_url   TEXT DEFAULT '' (optional tap target, currently unused)
--   sort_order INT  DEFAULT 0  admin-defined display order
--   active     BOOLEAN DEFAULT true   (ON/OFF toggle, never deletes)
--   created_at TIMESTAMPTZ DEFAULT now()
-- ============================================================

-- 1. TABLE (idempotent)
CREATE TABLE IF NOT EXISTS public.banners (
  id         BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  image_url  TEXT NOT NULL,
  title      TEXT DEFAULT '',
  link_url   TEXT DEFAULT '',
  sort_order INT DEFAULT 0,
  active     BOOLEAN DEFAULT true,
  created_at TIMESTAMPTZ DEFAULT now()
);

-- 2. RLS on
ALTER TABLE public.banners ENABLE ROW LEVEL SECURITY;

-- 3. PERMISSIONS (PostgREST roles)
-- RLS still decides WHICH rows each role can touch.
GRANT SELECT ON public.banners TO anon, authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.banners TO authenticated;

-- 4. INDEX for the exact Home Screen query (active banners in order)
CREATE INDEX IF NOT EXISTS idx_banners_active_sort
  ON public.banners (active, sort_order);

-- 5. RLS POLICIES
-- 5a. Anyone (anon + logged-in users) can read ONLY active banners.
DROP POLICY IF EXISTS "Public can view active banners" ON public.banners;
CREATE POLICY "Public can view active banners" ON public.banners
  FOR SELECT TO anon, authenticated
  USING (active = true);

-- 5b. Only admins can create / edit / delete / toggle / reorder banners.
--     Admin = JWT `is_admin` claim, user_metadata `is_admin`, or the owner
--     e-mail. If your admin login differs, replace the e-mail before running.
DROP POLICY IF EXISTS "Admins can manage banners" ON public.banners;
CREATE POLICY "Admins can manage banners" ON public.banners
  FOR ALL TO authenticated
  USING (
    auth.jwt() ->> 'is_admin' = 'true'
    OR auth.jwt() -> 'user_metadata' ->> 'is_admin' = 'true'
    OR auth.jwt() ->> 'email' = '7398500509@onedistrict.app'
  )
  WITH CHECK (
    auth.jwt() ->> 'is_admin' = 'true'
    OR auth.jwt() -> 'user_metadata' ->> 'is_admin' = 'true'
    OR auth.jwt() ->> 'email' = '7398500509@onedistrict.app'
  );

-- 6. STORAGE: banner images live in the existing public `listings` bucket
--    under `banners/...`. Make sure the bucket + read policy exist
--    (also covered by 008_storage_buckets_setup.sql — safe to re-run).
INSERT INTO storage.buckets (id, name, public)
VALUES ('listings', 'listings', true)
ON CONFLICT (id) DO UPDATE SET public = EXCLUDED.public;

DROP POLICY IF EXISTS "listings public read" ON storage.objects;
CREATE POLICY "listings public read" ON storage.objects
  FOR SELECT TO anon, authenticated USING (bucket_id = 'listings');

DROP POLICY IF EXISTS "listings authenticated write" ON storage.objects;
CREATE POLICY "listings authenticated write" ON storage.objects
  FOR INSERT TO authenticated WITH CHECK (bucket_id = 'listings');

DROP POLICY IF EXISTS "listings authenticated delete" ON storage.objects;
CREATE POLICY "listings authenticated delete" ON storage.objects
  FOR DELETE TO authenticated USING (bucket_id = 'listings');

-- 7. DIAGNOSTICS (just look at the output)
SELECT id, image_url, title, sort_order, active, created_at
FROM public.banners ORDER BY sort_order;

SELECT policyname, cmd, roles
FROM pg_policies
WHERE schemaname = 'public' AND tablename = 'banners'
ORDER BY policyname;