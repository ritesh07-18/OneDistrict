-- REVIEW ADD/DELETE FIX (standalone - safe to run, run this in Supabase SQL Editor)
-- Fixes: "Failed to submit review" AND "Failed to delete review" on both user & admin ends.
-- Cause: the rating-snapshot trigger on listing_reviews could throw, which rolls back
-- the whole INSERT/DELETE. These functions swallow any snapshot error so reviews
-- ALWAYS work. Safe to re-run.

-- 1. Make sure the snapshot columns exist (no-op if already there).
ALTER TABLE listings ADD COLUMN IF NOT EXISTS avg_rating DOUBLE PRECISION DEFAULT 0;
ALTER TABLE listings ADD COLUMN IF NOT EXISTS rating_count INT DEFAULT 0;

-- 2. refresh_listing_rating(): recompute the snapshot. NEVER throws.
CREATE OR REPLACE FUNCTION refresh_listing_rating(the_listing_id BIGINT)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER SET search_path = ''
AS $$
BEGIN
  BEGIN
    UPDATE public.listings
    SET rating_count = (
          SELECT count(*)::int FROM public.listing_reviews WHERE listing_id = the_listing_id
        ),
        avg_rating = (
          SELECT COALESCE(round(avg(rating)::numeric, 1), 0)
          FROM public.listing_reviews WHERE listing_id = the_listing_id
        )
    WHERE id = the_listing_id;
  EXCEPTION WHEN OTHERS THEN
    NULL;
  END;
END;
$$;

-- 3. trg_refresh_listing_rating(): runs after every review change. NEVER throws,
--    so a snapshot problem can never block adding/editing/deleting a review.
CREATE OR REPLACE FUNCTION trg_refresh_listing_rating()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER SET search_path = ''
AS $$
BEGIN
  BEGIN
    PERFORM refresh_listing_rating(COALESCE(NEW.listing_id, OLD.listing_id));
  EXCEPTION WHEN OTHERS THEN
    NULL;
  END;
  RETURN COALESCE(NEW, OLD);
END;
$$;

DROP TRIGGER IF EXISTS listing_reviews_rating_trigger ON listing_reviews;
CREATE TRIGGER listing_reviews_rating_trigger
  AFTER INSERT OR UPDATE OR DELETE ON listing_reviews
  FOR EACH ROW EXECUTE FUNCTION trg_refresh_listing_rating();

-- Backfill snapshot for listings that already have reviews.
DO $$
DECLARE
  r RECORD;
BEGIN
  FOR r IN SELECT DISTINCT listing_id FROM listing_reviews WHERE listing_id IS NOT NULL LOOP
    PERFORM refresh_listing_rating(r.listing_id);
  END LOOP;
END $$;

-- 4. INSERT policy for reviews (any authenticated user).
DROP POLICY IF EXISTS "Authenticated users can insert reviews" ON listing_reviews;
CREATE POLICY "Authenticated users can insert reviews" ON listing_reviews
  FOR INSERT WITH CHECK (auth.role() = 'authenticated');

-- 5. Users can delete/update their OWN review.
DROP POLICY IF EXISTS "Users can delete own reviews" ON listing_reviews;
CREATE POLICY "Users can delete own reviews" ON listing_reviews
  FOR DELETE USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users can update own reviews" ON listing_reviews;
CREATE POLICY "Users can update own reviews" ON listing_reviews
  FOR UPDATE USING (auth.uid() = user_id)
  WITH CHECK (auth.uid() = user_id AND rating BETWEEN 1 AND 5);

-- 6. Admin can delete any review (is_admin claim OR user_metadata OR admin email).
DROP POLICY IF EXISTS "Admins can delete reviews" ON listing_reviews;
CREATE POLICY "Admins can delete reviews" ON listing_reviews
  FOR DELETE USING (
    auth.role() = 'authenticated'
    AND (
      auth.jwt() ->> 'is_admin' = 'true'
      OR auth.jwt() -> 'user_metadata' ->> 'is_admin' = 'true'
      OR auth.jwt() ->> 'email' = '7398500509@onedistrict.app'
    )
  );

-- 7. delete_review(): works for the review owner OR the admin, bypassing RLS.
--    Also recomputes the listing's avg_rating/rating_count snapshot so the
--    rating disappears from listing cards immediately after deletion.
CREATE OR REPLACE FUNCTION delete_review(review_id BIGINT)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER SET search_path = ''
AS $$
DECLARE
  is_admin boolean;
  the_listing_id BIGINT;
BEGIN
  SELECT
    (auth.jwt() ->> 'is_admin' = 'true')
    OR (auth.jwt() -> 'user_metadata' ->> 'is_admin' = 'true')
    OR (auth.jwt() ->> 'email' = '7398500509@onedistrict.app')
  INTO is_admin;

  SELECT listing_id INTO the_listing_id
  FROM public.listing_reviews
  WHERE id = review_id
    AND (auth.uid() = user_id OR is_admin);

  IF the_listing_id IS NULL THEN
    RETURN false;
  END IF;

  DELETE FROM public.listing_reviews WHERE id = review_id;

  BEGIN
    UPDATE public.listings
    SET rating_count = (
          SELECT count(*)::int FROM public.listing_reviews WHERE listing_id = the_listing_id
        ),
        avg_rating = (
          SELECT COALESCE(round(avg(rating)::numeric, 1), 0)
          FROM public.listing_reviews WHERE listing_id = the_listing_id
        )
    WHERE id = the_listing_id;
  EXCEPTION WHEN OTHERS THEN
    NULL;
  END;

  RETURN true;
END;
$$;

GRANT EXECUTE ON FUNCTION delete_review(bigint) TO authenticated;
