-- ============================================================
-- CACHE LISTING COORDINATES
--
-- Many listings were created with only a free-text `location` ("beside CMS
-- School") and no map pin. The client geocodes that text and calls this RPC to
-- remember the resolved point, so the map preview and "Get directions" point
-- at the real place without re-geocoding on every view.
--
-- Safety:
--   * SECURITY DEFINER so it can fill rows the viewer does not own.
--   * Only ever writes when BOTH coordinates are still NULL (first writer
--     wins) — it never overwrites a user-picked or previously cached pin.
--   * Validates the coordinate ranges.
--
-- Safe to re-run (CREATE OR REPLACE).
-- Apply:  supabase db query --linked -f supabase/migrations/040_cache_listing_coordinates.sql
-- ============================================================

CREATE OR REPLACE FUNCTION public.cache_listing_coordinates(
  p_listing_id bigint,
  p_lat double precision,
  p_lng double precision,
  p_address text DEFAULT NULL
) RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF p_lat IS NULL OR p_lng IS NULL
     OR p_lat < -90 OR p_lat > 90
     OR p_lng < -180 OR p_lng > 180 THEN
    RETURN;
  END IF;

  UPDATE public.listings
     SET latitude  = p_lat,
         longitude = p_lng,
         address   = COALESCE(NULLIF(btrim(p_address), ''), address)
   WHERE id = p_listing_id
     AND latitude IS NULL
     AND longitude IS NULL;
END;
$$;

COMMENT ON FUNCTION public.cache_listing_coordinates(bigint, double precision, double precision, text)
  IS 'Idempotently stores a geocoded pin for a listing that still has no coordinates.';

GRANT EXECUTE ON FUNCTION public.cache_listing_coordinates(bigint, double precision, double precision, text) TO authenticated;
