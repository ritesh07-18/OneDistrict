-- ============================================================
-- EVENT VENUE GEOLOCATION
--
-- The `events` table has had latitude/longitude columns since 021 but nothing
-- ever wrote or read them. This migration:
--   * extends `event_upsert_event` to accept the venue coordinates, and
--   * adds `events_nearby(...)` for distance-filtered event discovery.
--
-- The old fixed-arity overloads are dropped first so PostgREST resolves a
-- single function (avoids PGRST203 ambiguity from multiple candidates).
--
-- Safe to re-run.
-- Apply:  supabase db query --linked -f supabase/migrations/038_events_venue_geo.sql
-- ============================================================

ALTER TABLE public.events
  ADD COLUMN IF NOT EXISTS latitude double precision,
  ADD COLUMN IF NOT EXISTS longitude double precision;

CREATE INDEX IF NOT EXISTS idx_events_geo
  ON public.events(latitude, longitude)
  WHERE latitude IS NOT NULL AND longitude IS NOT NULL;

-- Drop every previous signature of the upsert so only the geo-aware one remains.
DROP FUNCTION IF EXISTS public.event_upsert_event(
  UUID,TEXT,TEXT,TEXT,TEXT,TEXT,TEXT,TEXT,TEXT,TEXT,TEXT,TEXT,TEXT,TEXT,TEXT,BOOLEAN,INT
);
DROP FUNCTION IF EXISTS public.event_upsert_event(
  UUID,TEXT,TEXT,TEXT,TEXT,TEXT,TEXT,TEXT,TEXT,DATE,TIME,TIME,TEXT,TEXT,TEXT,BOOLEAN,INT
);
DROP FUNCTION IF EXISTS public.event_upsert_event(
  UUID,TEXT,TEXT,TEXT,TEXT,TEXT,TEXT,TEXT,TEXT,DATE,TIME,TIME,TEXT,TEXT,TEXT,BOOLEAN,INT,
  DOUBLE PRECISION,DOUBLE PRECISION
);

CREATE FUNCTION public.event_upsert_event(
  p_event_id UUID,
  p_event_code TEXT,
  p_event_name TEXT,
  p_event_type TEXT,
  p_banner_image TEXT,
  p_description TEXT,
  p_venue_name TEXT,
  p_venue_address TEXT,
  p_location TEXT,
  p_event_date DATE,
  p_start_time TIME,
  p_end_time TIME,
  p_organizer_name TEXT,
  p_organizer_contact TEXT,
  p_status TEXT,
  p_featured_on_home BOOLEAN,
  p_max_tickets_per_order INT,
  p_latitude DOUBLE PRECISION DEFAULT NULL,
  p_longitude DOUBLE PRECISION DEFAULT NULL
) RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE
  v_row RECORD;
  v_code TEXT;
BEGIN
  IF NOT public.event_is_admin() THEN RAISE EXCEPTION 'UNAUTHORIZED'; END IF;

  IF p_event_id IS NULL THEN
    v_code := upper(NULLIF(trim(coalesce(p_event_code,'')), ''));
    IF v_code IS NULL THEN RAISE EXCEPTION 'EVENT_CODE_REQUIRED'; END IF;
    IF EXISTS (SELECT 1 FROM public.events WHERE event_code = v_code) THEN
      RAISE EXCEPTION 'EVENT_CODE_EXISTS';
    END IF;
    INSERT INTO public.events (
      event_code, event_name, event_type, banner_image, description,
      venue_name, venue_address, location, latitude, longitude,
      event_date, start_time, end_time,
      organizer_name, organizer_contact, status, featured_on_home, max_tickets_per_order
    ) VALUES (
      v_code, p_event_name, COALESCE(p_event_type,'other'), COALESCE(p_banner_image,''),
      COALESCE(p_description,''), COALESCE(p_venue_name,''), COALESCE(p_venue_address,''),
      COALESCE(p_location,''), p_latitude, p_longitude, p_event_date, p_start_time, p_end_time,
      COALESCE(p_organizer_name,''), COALESCE(p_organizer_contact,''),
      COALESCE(p_status,'draft'), COALESCE(p_featured_on_home,false),
      COALESCE(p_max_tickets_per_order, 10)
    ) RETURNING * INTO v_row;
  ELSE
    UPDATE public.events SET
      event_name = p_event_name,
      event_type = COALESCE(p_event_type,'other'),
      banner_image = COALESCE(NULLIF(p_banner_image,''), banner_image),
      description = COALESCE(p_description,''),
      venue_name = COALESCE(p_venue_name,''),
      venue_address = COALESCE(p_venue_address,''),
      location = COALESCE(p_location,''),
      latitude = COALESCE(p_latitude, latitude),
      longitude = COALESCE(p_longitude, longitude),
      event_date = p_event_date,
      start_time = p_start_time,
      end_time = p_end_time,
      organizer_name = COALESCE(p_organizer_name,''),
      organizer_contact = COALESCE(p_organizer_contact,''),
      status = COALESCE(p_status,'draft'),
      featured_on_home = COALESCE(p_featured_on_home,false),
      max_tickets_per_order = COALESCE(p_max_tickets_per_order, 10)
    WHERE id = p_event_id
    RETURNING * INTO v_row;
    IF v_row.id IS NULL THEN RAISE EXCEPTION 'EVENT_NOT_FOUND'; END IF;
  END IF;

  RETURN to_jsonb(v_row);
END $$;

GRANT EXECUTE ON FUNCTION public.event_upsert_event(
  UUID,TEXT,TEXT,TEXT,TEXT,TEXT,TEXT,TEXT,TEXT,DATE,TIME,TIME,TEXT,TEXT,TEXT,BOOLEAN,INT,
  DOUBLE PRECISION,DOUBLE PRECISION
) TO authenticated;

-- ---------------------------------------------------------------------------
-- Distance-filtered events (only events with their own pin).
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.events_nearby(
  p_lat double precision,
  p_lng double precision,
  p_radius_km double precision DEFAULT 10,
  p_limit int DEFAULT 100,
  p_offset int DEFAULT 0
) RETURNS SETOF jsonb
LANGUAGE sql STABLE AS $$
  SELECT to_jsonb(e) || jsonb_build_object('distance_km', round(d.dist::numeric, 1))
  FROM public.events e
  CROSS JOIN LATERAL (
    SELECT public.geo_distance_km(p_lat, p_lng, e.latitude, e.longitude) AS dist
  ) d
  WHERE e.status = 'active'
    AND e.latitude IS NOT NULL
    AND e.longitude IS NOT NULL
    AND (p_radius_km IS NULL OR d.dist <= p_radius_km)
  ORDER BY d.dist ASC, e.event_date ASC
  LIMIT GREATEST(1, LEAST(COALESCE(p_limit, 100), 300))
  OFFSET GREATEST(0, COALESCE(p_offset, 0));
$$;

COMMENT ON FUNCTION public.events_nearby(double precision, double precision, double precision, int, int)
  IS 'Active events with a pinned venue within p_radius_km, nearest first, with distance_km.';

GRANT EXECUTE ON FUNCTION public.events_nearby(double precision, double precision, double precision, int, int) TO anon, authenticated;
