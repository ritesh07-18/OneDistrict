-- ============================================================
-- LISTINGS GEO SEARCH
--
-- Server-side radius and viewport queries for the Explore Map and for
-- "nearby" listings. Distance is computed with geo_distance_km() (added in
-- 035). Listings without their own pin fall back to the centre of their
-- `district` town from `places`, so the hundreds of pre-geolocation listings
-- stay discoverable on the map.
--
-- Returns `jsonb` rows: the full listing object plus `distance_km`.
--
-- Safe to re-run (CREATE OR REPLACE).
-- Apply:  supabase db query --linked -f supabase/migrations/036_listings_geo_search.sql
-- ============================================================

-- ---------------------------------------------------------------------------
-- 1. Radius search
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.search_listings_nearby(
  p_lat double precision,
  p_lng double precision,
  p_radius_km double precision DEFAULT 10,
  p_types text[] DEFAULT NULL,
  p_categories text[] DEFAULT NULL,
  p_district text DEFAULT NULL,
  p_limit int DEFAULT 100,
  p_offset int DEFAULT 0
) RETURNS SETOF jsonb
LANGUAGE sql STABLE AS $$
  SELECT to_jsonb(l)
       || jsonb_build_object('distance_km', round(d.dist::numeric, 1))
  FROM public.listings l
  LEFT JOIN LATERAL (
    SELECT pl.latitude, pl.longitude
    FROM public.places pl
    WHERE lower(pl.name) = lower(coalesce(l.district, ''))
      AND pl.kind = 'city'
      AND pl.is_active
    LIMIT 1
  ) pl ON true
  CROSS JOIN LATERAL (
    SELECT public.geo_distance_km(
      p_lat, p_lng,
      COALESCE(l.latitude, pl.latitude),
      COALESCE(l.longitude, pl.longitude)
    ) AS dist
  ) d
  WHERE l.status = 'approved'
    AND (l.expires_at IS NULL OR l.expires_at > now())
    AND COALESCE(l.latitude, pl.latitude) IS NOT NULL
    AND (p_types IS NULL OR l.type = ANY(p_types))
    AND (p_categories IS NULL OR l.category = ANY(p_categories))
    AND (p_district IS NULL OR p_district = '' OR lower(coalesce(l.district, '')) = lower(p_district))
    AND (p_radius_km IS NULL OR d.dist <= p_radius_km)
  ORDER BY d.dist ASC, l.created_at DESC
  LIMIT GREATEST(1, LEAST(COALESCE(p_limit, 100), 300))
  OFFSET GREATEST(0, COALESCE(p_offset, 0));
$$;

COMMENT ON FUNCTION public.search_listings_nearby(double precision, double precision, double precision, text[], text[], text, int, int)
  IS 'Approved listings within p_radius_km of (p_lat,p_lng), nearest first, with distance_km.';

-- ---------------------------------------------------------------------------
-- 2. Viewport (bounding-box) search — used by "search this area"
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.search_listings_in_bounds(
  p_min_lat double precision,
  p_min_lng double precision,
  p_max_lat double precision,
  p_max_lng double precision,
  p_types text[] DEFAULT NULL,
  p_categories text[] DEFAULT NULL,
  p_district text DEFAULT NULL,
  p_limit int DEFAULT 200,
  p_offset int DEFAULT 0
) RETURNS SETOF jsonb
LANGUAGE sql STABLE AS $$
  SELECT to_jsonb(l)
       || jsonb_build_object(
            'effective_lat', COALESCE(l.latitude, pl.latitude),
            'effective_lng', COALESCE(l.longitude, pl.longitude)
          )
  FROM public.listings l
  LEFT JOIN LATERAL (
    SELECT pl2.latitude, pl2.longitude
    FROM public.places pl2
    WHERE lower(pl2.name) = lower(coalesce(l.district, ''))
      AND pl2.kind = 'city'
      AND pl2.is_active
    LIMIT 1
  ) pl ON true
  WHERE l.status = 'approved'
    AND (l.expires_at IS NULL OR l.expires_at > now())
    AND COALESCE(l.latitude, pl.latitude) IS NOT NULL
    AND COALESCE(l.latitude, pl.latitude) BETWEEN p_min_lat AND p_max_lat
    AND COALESCE(l.longitude, pl.longitude) BETWEEN p_min_lng AND p_max_lng
    AND (p_types IS NULL OR l.type = ANY(p_types))
    AND (p_categories IS NULL OR l.category = ANY(p_categories))
    AND (p_district IS NULL OR p_district = '' OR lower(coalesce(l.district, '')) = lower(p_district))
  ORDER BY l.created_at DESC
  LIMIT GREATEST(1, LEAST(COALESCE(p_limit, 200), 500))
  OFFSET GREATEST(0, COALESCE(p_offset, 0));
$$;

COMMENT ON FUNCTION public.search_listings_in_bounds(double precision, double precision, double precision, double precision, text[], text[], text, int, int)
  IS 'Approved listings whose effective pin falls inside a viewport, with effective_lat/lng.';

GRANT EXECUTE ON FUNCTION public.search_listings_nearby(double precision, double precision, double precision, text[], text[], text, int, int) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.search_listings_in_bounds(double precision, double precision, double precision, double precision, text[], text[], text, int, int) TO anon, authenticated;
