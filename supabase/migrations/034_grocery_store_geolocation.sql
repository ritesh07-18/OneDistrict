-- ============================================================
-- GROCERY STORE GEOLOCATION
--
-- Lets an admin pin a store's map location (latitude/longitude) when
-- creating it, so customers can get directions to the shop and the
-- delivery service-area check has a real origin.
--
-- The columns already exist (014_grocery_ordering_setup.sql); this only
-- extends the create RPC to accept them. Store owners set/update them on
-- the store edit screen through a direct table update, which RLS already
-- permits, so no update RPC is required.
--
-- Safe to re-run.
-- ============================================================

-- Drop the previous overloads so the new superset replaces them
-- (avoids a PostgREST "ambiguous function" error once several would exist).
DROP FUNCTION IF EXISTS public.admin_create_store(text, text, text, text, text);
DROP FUNCTION IF EXISTS public.admin_create_store(
  text, text, text, text, text, text, text, boolean, text, text, numeric
);
DROP FUNCTION IF EXISTS public.admin_create_store(
  text, text, text, text, text, text, text, boolean, text, text, numeric, numeric
);

CREATE OR REPLACE FUNCTION public.admin_create_store(
  p_name text,
  p_location text DEFAULT ''::text,
  p_phone text DEFAULT ''::text,
  p_description text DEFAULT ''::text,
  p_image_url text DEFAULT ''::text,
  p_operating_status text DEFAULT 'open'::text,
  p_next_open_time text DEFAULT ''::text,
  p_delivery_available boolean DEFAULT true,
  p_delivery_info text DEFAULT ''::text,
  p_delivery_window text DEFAULT 'Same-day delivery'::text,
  p_service_radius_km numeric DEFAULT 5,
  p_minimum_order_value numeric DEFAULT 0,
  p_latitude double precision DEFAULT NULL,
  p_longitude double precision DEFAULT NULL
) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $function$
DECLARE
  v_id bigint;
BEGIN
  IF COALESCE(auth.jwt() ->> 'is_admin', 'false') <> 'true'
     AND COALESCE(auth.jwt() ->> 'email', '') <> '7398500509@onedistrict.app' THEN
    RAISE EXCEPTION 'UNAUTHORIZED';
  END IF;

  IF p_name IS NULL OR btrim(p_name) = '' THEN
    RAISE EXCEPTION 'NAME_REQUIRED';
  END IF;

  INSERT INTO grocery_shops (
    name, location, phone, description, image_url,
    operating_status, next_open_time, delivery_available,
    delivery_info, expected_delivery_window, service_radius_km,
    minimum_order_value, latitude, longitude
  )
  VALUES (
    btrim(p_name),
    COALESCE(NULLIF(p_location, ''), ''),
    COALESCE(NULLIF(p_phone, ''), ''),
    COALESCE(NULLIF(p_description, ''), ''),
    COALESCE(NULLIF(p_image_url, ''), ''),
    CASE WHEN p_operating_status IN ('open', 'closed') THEN p_operating_status ELSE 'open' END,
    COALESCE(NULLIF(p_next_open_time, ''), ''),
    COALESCE(p_delivery_available, true),
    COALESCE(NULLIF(p_delivery_info, ''), ''),
    COALESCE(NULLIF(p_delivery_window, ''), 'Same-day delivery'),
    COALESCE(NULLIF(p_service_radius_km, 0), 5),
    COALESCE(p_minimum_order_value, 0),
    p_latitude,
    p_longitude
  )
  RETURNING id INTO v_id;

  RETURN jsonb_build_object('store_id', v_id, 'name', btrim(p_name));
END;
$function$;

GRANT EXECUTE ON FUNCTION public.admin_create_store(
  text, text, text, text, text, text, text, boolean, text, text, numeric, numeric,
  double precision, double precision
) TO authenticated;

COMMENT ON COLUMN grocery_shops.latitude  IS 'WGS84 latitude of the shop picked on the map (nullable).';
COMMENT ON COLUMN grocery_shops.longitude IS 'WGS84 longitude of the shop picked on the map (nullable).';
