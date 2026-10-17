-- ===========================================================================
-- 061_fix_delivery_available_orders_type.sql
--
-- BUG: public.delivery_available_orders() raised at runtime
--        structure of query does not match function result type
--        Returned type numeric does not match expected type double precision
--        in column 11 (distance_km)
--
-- The RETURNS TABLE declares `distance_km double precision`, but the body
-- emits `round(geo_distance_km(...)::numeric, 1)`, which is `numeric`
-- (Postgres has no round(double precision, int)). plpgsql validates the
-- RETURN QUERY shape at execution, so EVERY call failed — the delivery
-- partner app's available-jobs pool was always empty (the client swallows
-- the RPC error and keeps the previous list).
--
-- Introduced in 050 and carried through 053/059. Fixed by casting the rounded
-- value back to double precision. Idempotent; safe to re-run.
--
-- Apply: supabase db query --linked -f supabase/migrations/061_fix_delivery_available_orders_type.sql
-- ===========================================================================

CREATE OR REPLACE FUNCTION public.delivery_available_orders()
RETURNS TABLE (
  order_id bigint,
  order_no text,
  store_id bigint,
  store_name text,
  store_lat double precision,
  store_lng double precision,
  delivery_address text,
  delivery_landmark text,
  delivery_lat double precision,
  delivery_lng double precision,
  distance_km double precision,
  total numeric,
  item_count int,
  created_at timestamptz,
  partner_payout numeric
)
LANGUAGE plpgsql SECURITY DEFINER AS $$
DECLARE
  v_partner public.delivery_partners;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'LOGIN_REQUIRED'; END IF;
  SELECT * INTO v_partner FROM public.delivery_partners WHERE user_id = auth.uid();
  IF v_partner.id IS NULL THEN RAISE EXCEPTION 'PARTNER_NOT_FOUND'; END IF;

  RETURN QUERY
  SELECT
    o.id, o.order_no, o.store_id, s.name,
    s.latitude, s.longitude,
    o.delivery_address, o.delivery_landmark, o.delivery_lat, o.delivery_lng,
    CASE
      WHEN v_partner.current_lat IS NULL OR s.latitude IS NULL THEN NULL
      ELSE round(public.geo_distance_km(v_partner.current_lat, v_partner.current_lng, s.latitude, s.longitude)::numeric, 1)::double precision
    END AS distance_km,
    o.total,
    (SELECT count(*)::int FROM public.grocery_order_items i WHERE i.order_id = o.id),
    o.created_at,
    public.delivery_partner_payout_for(o.id)
  FROM public.grocery_orders o
  JOIN public.grocery_shops s ON s.id = o.store_id
  WHERE o.status IN ('PENDING_STORE_APPROVAL', 'STORE_ACCEPTED', 'PREPARING', 'PACKED')
    AND o.delivery_partner_id IS NULL
    AND s.delivery_available IS NOT FALSE
    AND (
      v_partner.current_lat IS NULL OR s.latitude IS NULL OR s.longitude IS NULL
      OR public.geo_distance_km(v_partner.current_lat, v_partner.current_lng, s.latitude, s.longitude)
         <= COALESCE(NULLIF(s.service_radius_km, 0),
                     COALESCE((SELECT value::numeric FROM public.grocery_config WHERE key = 'service_radius_km'), 5))
    )
  ORDER BY o.created_at ASC
  LIMIT 50;
END $$;

GRANT EXECUTE ON FUNCTION public.delivery_available_orders() TO authenticated;
