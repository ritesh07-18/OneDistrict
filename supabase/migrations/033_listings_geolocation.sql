-- ============================================================
-- LISTINGS GEOLOCATION
-- Run this entire file in your Supabase SQL Editor (Dashboard > SQL Editor).
-- Safe to re-run (ADD COLUMN IF NOT EXISTS / CREATE INDEX IF NOT EXISTS).
--
-- Adds map coordinates + a resolved address to listings so the client can
-- drop a pin on the map and open directions. `location` (free text) stays the
-- canonical human address; `address` caches the reverse-geocoded string.
--
-- The client writes these only when the user actually picks a point, so
-- listings created before this migration keep working untouched.
-- ============================================================

ALTER TABLE listings ADD COLUMN IF NOT EXISTS latitude DOUBLE PRECISION;
ALTER TABLE listings ADD COLUMN IF NOT EXISTS longitude DOUBLE PRECISION;
ALTER TABLE listings ADD COLUMN IF NOT EXISTS address TEXT;

-- Both coordinates must be present for a listing to be mappable.
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint WHERE conname = 'listings_lat_lng_pair'
  ) THEN
    ALTER TABLE listings ADD CONSTRAINT listings_lat_lng_pair
      CHECK (
        (latitude IS NULL AND longitude IS NULL)
        OR (latitude IS NOT NULL AND longitude IS NOT NULL)
      );
  END IF;
END $$;

CREATE INDEX IF NOT EXISTS listings_lat_lng_idx
  ON listings (latitude, longitude)
  WHERE latitude IS NOT NULL AND longitude IS NOT NULL;

COMMENT ON COLUMN listings.latitude IS 'WGS84 latitude picked on the map (nullable).';
COMMENT ON COLUMN listings.longitude IS 'WGS84 longitude picked on the map (nullable).';
COMMENT ON COLUMN listings.address IS 'Reverse-geocoded address cached from Mapbox at pick time.';
