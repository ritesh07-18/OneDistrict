-- ============================================================
-- ADMIN GEO RPCs
--
-- Master-admin tools for the "Location & Coverage" section:
--   * admin_set_listing_location  - pin / move / clear a listing's coordinates
--   * admin_upsert_place          - add or edit a supported city / locality
--   * admin_delete_place          - remove a place
--   * admin_save_geo_setting      - change a discovery-radius setting
--   * admin_geo_overview          - coverage counters for the dashboard
--
-- Admin gate: public.is_admin() (profiles.role, database-controlled) OR the
-- non-forgeable hardcoded-email claim.
--
-- Safe to re-run (CREATE OR REPLACE).
-- Apply:  supabase db query --linked -f supabase/migrations/039_admin_geo_rpcs.sql
-- ============================================================

-- ---------------------------------------------------------------------------
-- 1. Set / clear a listing's coordinates (admin only).
--    Passing NULL for both lat and lng clears the pin.
-- ---------------------------------------------------------------------------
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

-- ---------------------------------------------------------------------------
-- 2. Add / edit a place (admin only).
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.admin_upsert_place(
  p_id BIGINT,
  p_name TEXT,
  p_kind TEXT DEFAULT 'city',
  p_district TEXT DEFAULT NULL,
  p_latitude DOUBLE PRECISION DEFAULT NULL,
  p_longitude DOUBLE PRECISION DEFAULT NULL,
  p_is_active BOOLEAN DEFAULT TRUE
) RETURNS JSONB
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
  v_row RECORD;
  v_admin BOOLEAN;
BEGIN
  SELECT (public.is_admin() OR (SELECT auth.jwt() ->> 'email') = '7398500509@onedistrict.app')
  INTO v_admin;
  IF NOT v_admin THEN RAISE EXCEPTION 'UNAUTHORIZED'; END IF;
  IF p_name IS NULL OR btrim(p_name) = '' THEN RAISE EXCEPTION 'NAME_REQUIRED'; END IF;
  IF p_latitude IS NULL OR p_longitude IS NULL THEN RAISE EXCEPTION 'COORDINATES_REQUIRED'; END IF;

  IF p_id IS NULL THEN
    INSERT INTO public.places (name, kind, district, latitude, longitude, is_active, updated_at)
    VALUES (
      btrim(p_name),
      COALESCE(NULLIF(p_kind, ''), 'city'),
      COALESCE(NULLIF(p_district, ''), btrim(p_name)),
      p_latitude, p_longitude, COALESCE(p_is_active, true), now()
    )
    RETURNING * INTO v_row;
  ELSE
    UPDATE public.places SET
      name = btrim(p_name),
      kind = COALESCE(NULLIF(p_kind, ''), kind),
      district = COALESCE(p_district, district),
      latitude = p_latitude,
      longitude = p_longitude,
      is_active = COALESCE(p_is_active, true),
      updated_at = now()
    WHERE id = p_id
    RETURNING * INTO v_row;
    IF v_row.id IS NULL THEN RAISE EXCEPTION 'PLACE_NOT_FOUND'; END IF;
  END IF;

  RETURN to_jsonb(v_row);
END $$;

GRANT EXECUTE ON FUNCTION public.admin_upsert_place(BIGINT, TEXT, TEXT, TEXT, DOUBLE PRECISION, DOUBLE PRECISION, BOOLEAN) TO authenticated;

-- ---------------------------------------------------------------------------
-- 3. Delete a place (admin only).
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.admin_delete_place(p_id BIGINT)
RETURNS BOOLEAN
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
  v_admin BOOLEAN;
BEGIN
  SELECT (public.is_admin() OR (SELECT auth.jwt() ->> 'email') = '7398500509@onedistrict.app')
  INTO v_admin;
  IF NOT v_admin THEN RAISE EXCEPTION 'UNAUTHORIZED'; END IF;
  DELETE FROM public.places WHERE id = p_id;
  RETURN FOUND;
END $$;

GRANT EXECUTE ON FUNCTION public.admin_delete_place(BIGINT) TO authenticated;

-- ---------------------------------------------------------------------------
-- 4. Save a geo setting (admin only).
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.admin_save_geo_setting(p_key TEXT, p_value JSONB)
RETURNS JSONB
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
  v_admin BOOLEAN;
BEGIN
  SELECT (public.is_admin() OR (SELECT auth.jwt() ->> 'email') = '7398500509@onedistrict.app')
  INTO v_admin;
  IF NOT v_admin THEN RAISE EXCEPTION 'UNAUTHORIZED'; END IF;
  IF p_key IS NULL OR btrim(p_key) = '' THEN RAISE EXCEPTION 'KEY_REQUIRED'; END IF;

  INSERT INTO public.geo_settings (key, value, updated_at)
  VALUES (btrim(p_key), COALESCE(p_value, '{}'::jsonb), now())
  ON CONFLICT (key) DO UPDATE SET value = EXCLUDED.value, updated_at = now();

  RETURN jsonb_build_object('key', btrim(p_key), 'value', COALESCE(p_value, '{}'::jsonb));
END $$;

GRANT EXECUTE ON FUNCTION public.admin_save_geo_setting(TEXT, JSONB) TO authenticated;

-- ---------------------------------------------------------------------------
-- 5. Coverage overview (admin only).
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.admin_geo_overview()
RETURNS JSONB
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
  v_admin BOOLEAN;
  v_total BIGINT;
  v_with_coords BIGINT;
  v_without_coords BIGINT;
  v_stores BIGINT;
  v_stores_with_coords BIGINT;
  v_places BIGINT;
  v_by_district JSONB;
BEGIN
  SELECT (public.is_admin() OR (SELECT auth.jwt() ->> 'email') = '7398500509@onedistrict.app')
  INTO v_admin;
  IF NOT v_admin THEN RAISE EXCEPTION 'UNAUTHORIZED'; END IF;

  SELECT count(*),
         count(*) FILTER (WHERE latitude IS NOT NULL AND longitude IS NOT NULL)
  INTO v_total, v_with_coords
  FROM public.listings WHERE status = 'approved';
  v_without_coords := v_total - v_with_coords;

  SELECT count(*), count(*) FILTER (WHERE latitude IS NOT NULL AND longitude IS NOT NULL)
  INTO v_stores, v_stores_with_coords
  FROM public.grocery_shops WHERE is_active IS DISTINCT FROM false;

  SELECT count(*) INTO v_places FROM public.places;

  SELECT COALESCE(jsonb_object_agg(d.district, d.cnt), '{}'::jsonb) INTO v_by_district
  FROM (
    SELECT COALESCE(NULLIF(btrim(district), ''), 'Unspecified') AS district, count(*) AS district
    FROM public.listings
    WHERE status = 'approved'
    GROUP BY 1
    ORDER BY 2 DESC
  ) d;

  RETURN jsonb_build_object(
    'listings_total', v_total,
    'listings_with_coords', v_with_coords,
    'listings_without_coords', v_without_coords,
    'stores_total', v_stores,
    'stores_with_coords', v_stores_with_coords,
    'places_count', v_places,
    'listings_by_district', COALESCE(v_by_district, '{}'::jsonb)
  );
END $$;

GRANT EXECUTE ON FUNCTION public.admin_geo_overview() TO authenticated;
