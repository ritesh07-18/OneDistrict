-- REVIEW DELETE FIX (standalone - safe to run, only fixes review delete)
-- Run THIS section only in Supabase SQL Editor (Dashboard > SQL Editor > New query).
-- This adds everything needed for: user deleting own review + admin deleting any review.
-- Safe to re-run.

-- 1. Admin can delete any review (is_admin claim OR user_metadata OR admin email).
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

-- 2. Users can delete their OWN review.
DROP POLICY IF EXISTS "Users can delete own reviews" ON listing_reviews;
CREATE POLICY "Users can delete own reviews" ON listing_reviews
  FOR DELETE USING (auth.uid() = user_id);

-- 3. Users can update their OWN review.
DROP POLICY IF EXISTS "Users can update own reviews" ON listing_reviews;
CREATE POLICY "Users can update own reviews" ON listing_reviews
  FOR UPDATE USING (auth.uid() = user_id)
  WITH CHECK (auth.uid() = user_id AND rating BETWEEN 1 AND 5);

-- 4. delete_review(): works for the review owner OR the admin, bypassing RLS.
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
