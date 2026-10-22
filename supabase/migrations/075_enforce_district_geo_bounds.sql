-- ============================================================
-- ENFORCE DISTRICT GEO BOUNDS (BALRAMPUR)
--
-- Symptom: some listings had map pins / "Get directions" targets hundreds of
-- kilometres outside Balrampur. Cause: Mapbox forward geocoding of free-text
-- addresses with only a `proximity` *bias* (not a bound), plus no validation
-- when coordinates were cached or set by an admin. One bad first-writer guess
-- became permanent.
--
-- This migration:
--   1. Adds public.is_in_district(lat, lng) — bounds check (district box +
--      ~15 km margin). Must stay in sync with MapConstants.withinDistrict.
--   2. Re-hardens cache_listing_coordinates to reject out-of-district points.
--   3. Re-hardens admin_set_listing_location to reject out-of-district pins.
--   4. One-time cleanup: nulls out-of-district coordinates already stored on
--      listings, grocery shops and events. The free-text address is kept, so
--      those rows fall back to address-based directions and get re-resolved
--      inside the district on next view.
--
-- Safe to re-run.
-- Apply:  supabase db query --linked -f supabase/migrations/075_enforce_district_geo_bounds.sql
-- ============================================================

-- 1. District bounds helper ---------------------------------------

CREATE OR REPLACE FUNCTION public.is_in_district(
  p_lat double precision,
  p_lng double precision
) RETURNS boolean
LANGUAGE sql
STABLE
IMMUTABLE
SET search_path = public
AS $$
  SELECT p_lat IS NOT NULL
     AND p_lng IS NOT NULL
     AND p_lat BETWEEN 26.65 AND 28.10   -- district 26.80..27.95 + margin
     AND p_lng BETWEEN 81.65 AND 83.10;  -- district 81.80..82.95 + margin
$$;

COMMENT ON FUNCTION public.is_in_district(double precision, double precision)
  IS 'True when the coordinate lies inside Balrampur district (+ ~15 km margin).';

-- 2. Harden the lazy geocode cache --------------------------------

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

  -- NEW: never store a pin outside Balrampur district.
  IF NOT public.is_in_district(p_lat, p_lng) THEN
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
  IS 'Idempotently stores a geocoded pin for a listing that still has no coordinates. Out-of-district points are rejected.';

GRANT EXECUTE ON FUNCTION public.cache_listing_coordinates(bigint, double precision, double precision, text) TO authenticated;

-- 3. Harden the admin pin setter ----------------------------------

CREATE OR REPLACE FUNCTION public.admin_set_listing_location(
  p_listing_id BIGINT,
  p_latitude DOUBLE PRECISION DEFAULT NULL,
  p_longitude DOUBLE PRECISION DEFAULT NULL,
  p_address TEXT DEFAULT NULL
) RETURNS JSONB
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
  v_row RECORD;
  v_admin BOOLEAN;
BEGIN
  SELECT (public.is_admin() OR (SELECT auth.jwt() ->> 'email') = '7398500509@onedistrict.app')
  INTO v_admin;
  IF NOT v_admin THEN RAISE EXCEPTION 'UNAUTHORIZED'; END IF;

  IF (p_latitude IS NULL) <> (p_longitude IS NULL) THEN
    RAISE EXCEPTION 'INVALID_COORDINATES';
  END IF;

  -- NEW: pins must lie inside Balrampur district (NULL still clears).
  IF p_latitude IS NOT NULL AND NOT public.is_in_district(p_latitude, p_longitude) THEN
    RAISE EXCEPTION 'OUT_OF_DISTRICT';
  END IF;

  UPDATE public.listings
  SET latitude = p_latitude,
      longitude = p_longitude,
      address = COALESCE(p_address, address)
  WHERE id = p_listing_id
  RETURNING id, latitude, longitude, address INTO v_row;

  IF v_row.id IS NULL THEN RAISE EXCEPTION 'LISTING_NOT_FOUND'; END IF;

  RETURN jsonb_build_object(
    'id', v_row.id,
    'latitude', v_row.latitude,
    'longitude', v_row.longitude,
    'address', v_row.address
  );
END $$;

GRANT EXECUTE ON FUNCTION public.admin_set_listing_location(BIGINT, DOUBLE PRECISION, DOUBLE PRECISION, TEXT) TO authenticated;

-- 4. One-time cleanup of existing far-away pins -------------------
-- Coordinates outside the district are cleared (address is kept). The app
-- treats a missing pin as "geocode the free text address" and will only
-- accept a result inside the district.

UPDATE public.listings
   SET latitude = NULL,
       longitude = NULL
 WHERE latitude IS NOT NULL
   AND NOT public.is_in_district(latitude, longitude);

UPDATE public.grocery_shops
   SET latitude = NULL,
       longitude = NULL
 WHERE latitude IS NOT NULL
   AND NOT public.is_in_district(latitude, longitude);

UPDATE public.events
   SET latitude = NULL,
       longitude = NULL
 WHERE latitude IS NOT NULL
   AND NOT public.is_in_district(latitude, longitude);
