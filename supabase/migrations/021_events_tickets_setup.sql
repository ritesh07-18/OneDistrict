-- ============================================================
-- EVENT & TICKET BOOKING SYSTEM — V1  (OneDistrict)
-- Generic ticketing engine: Dandiya Nights, concerts, movies,
-- sports, cultural events, workshops — all data-driven.
-- Run this entire file in the Supabase SQL Editor. Safe to re-run.
-- ============================================================

-- ════════════════════════════════════════════════════════════
-- 0. EXTEND EXISTING BANNERS TABLE (home-screen event linking)
--    banner → event_id → Event Details page (generic, data-driven).
-- ════════════════════════════════════════════════════════════

ALTER TABLE public.banners
  ADD COLUMN IF NOT EXISTS link_type TEXT DEFAULT 'url';  -- url | event
-- NOTE: `event_id` + its FK are added in section 1b AFTER `events` is
-- created, so this file also runs cleanly on a brand-new database.
ALTER TABLE public.banners
  ADD COLUMN IF NOT EXISTS event_id UUID;

DROP POLICY IF EXISTS "Public can view active banners" ON public.banners;
CREATE POLICY "Public can view active banners" ON public.banners
  FOR SELECT TO anon, authenticated
  USING (active = true);

-- ════════════════════════════════════════════════════════════
-- 0b. NOTIFICATIONS SAFETY (the booking RPCs below write rows into the
--     shared `notifications` table). Making these columns idempotent here
--     means the ticketing module stays self-sufficient regardless of the
--     order in which migration files are applied on a database.
-- ════════════════════════════════════════════════════════════

-- `notifications` is a SHARED table owned by the push-notifications module —
-- guard so this file also runs when that migration hasn't been applied yet.
DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_tables WHERE schemaname = 'public' AND tablename = 'notifications') THEN
    ALTER TABLE public.notifications ADD COLUMN IF NOT EXISTS notification_type TEXT DEFAULT 'general';
    ALTER TABLE public.notifications ADD COLUMN IF NOT EXISTS recipient_user_id UUID;
    CREATE INDEX IF NOT EXISTS idx_notifications_recipient
      ON public.notifications(recipient_user_id);
    CREATE INDEX IF NOT EXISTS idx_notifications_type
      ON public.notifications(notification_type);
  END IF;
END $$;

-- ════════════════════════════════════════════════════════════
-- 1. EVENTS
-- ════════════════════════════════════════════════════════════

CREATE TABLE IF NOT EXISTS public.events (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  event_code TEXT UNIQUE NOT NULL,            -- short unique code used inside ticket ids e.g. DN
  event_name TEXT NOT NULL,
  event_type TEXT DEFAULT 'other',            -- dandiya | concert | movie | sports | exhibition | workshop | college | cultural | other
  banner_image TEXT DEFAULT '',
  description TEXT DEFAULT '',
  venue_name TEXT DEFAULT '',
  venue_address TEXT DEFAULT '',
  location TEXT DEFAULT '',
  latitude DOUBLE PRECISION,
  longitude DOUBLE PRECISION,
  event_date DATE,
  start_time TIME,
  end_time TIME,
  organizer_name TEXT DEFAULT '',
  organizer_contact TEXT DEFAULT '',
  status TEXT DEFAULT 'draft',                -- draft | active | inactive | completed | cancelled
  featured_on_home BOOLEAN DEFAULT false,
  max_tickets_per_order INT DEFAULT 10,
  created_at TIMESTAMPTZ DEFAULT now(),
  updated_at TIMESTAMPTZ DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_events_status ON public.events(status);
CREATE INDEX IF NOT EXISTS idx_events_date ON public.events(event_date);

-- ════════════════════════════════════════════════════════════
-- 1b. BANNERS → EVENT FK  (must come AFTER `events` is created)
--     `ADD CONSTRAINT IF NOT EXISTS` is NOT valid in PostgreSQL, so gate
--     the FK on a pg_constraint lookup to stay idempotent across re-runs.
-- ════════════════════════════════════════════════════════════
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint
    WHERE conname = 'banners_event_id_fkey'
      AND conrelid = 'public.banners'::regclass
  ) THEN
    ALTER TABLE public.banners
      ADD CONSTRAINT banners_event_id_fkey
      FOREIGN KEY (event_id) REFERENCES public.events(id) ON DELETE SET NULL;
  END IF;
END $$;

-- ════════════════════════════════════════════════════════════
-- 2. EVENT TICKET TYPES  (fully dynamic per event)
-- ════════════════════════════════════════════════════════════

CREATE TABLE IF NOT EXISTS public.event_ticket_types (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  event_id UUID NOT NULL REFERENCES public.events(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  description TEXT DEFAULT '',
  price NUMERIC(10,2) NOT NULL DEFAULT 0,
  age_rule TEXT DEFAULT '',                   -- free-text rule e.g. "Girls 10 years or below"
  total_quantity INT DEFAULT 0,               -- 0 = unlimited
  sold_quantity INT DEFAULT 0,
  max_per_order INT DEFAULT 5,
  active BOOLEAN DEFAULT true,
  sort_order INT DEFAULT 0,
  created_at TIMESTAMPTZ DEFAULT now(),
  updated_at TIMESTAMPTZ DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_ett_event ON public.event_ticket_types(event_id);
CREATE INDEX IF NOT EXISTS idx_ett_active ON public.event_ticket_types(event_id, active);
-- one ticket type name per event (keeps the seed idempotent)
CREATE UNIQUE INDEX IF NOT EXISTS uq_ett_event_name ON public.event_ticket_types(event_id, name);

-- ════════════════════════════════════════════════════════════
-- 3. BOOKINGS
-- ════════════════════════════════════════════════════════════

CREATE SEQUENCE IF NOT EXISTS public.event_booking_no_seq;

CREATE TABLE IF NOT EXISTS public.bookings (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  booking_no TEXT UNIQUE NOT NULL,            -- OD-BK-10245
  user_id UUID REFERENCES auth.users(id),
  event_id UUID NOT NULL REFERENCES public.events(id),
  customer_name TEXT NOT NULL,
  mobile TEXT NOT NULL,
  email TEXT DEFAULT '',
  total_tickets INT NOT NULL DEFAULT 0,
  total_amount NUMERIC(10,2) NOT NULL DEFAULT 0,
  payment_method TEXT DEFAULT 'gateway',      -- gateway only (Razorpay)
  payment_status TEXT DEFAULT 'pending',      -- pending | submitted | verified | failed | refunded
  booking_status TEXT DEFAULT 'pending',      -- pending | confirmed | cancelled | completed
  payment_ref TEXT DEFAULT '',
  payment_settings_snapshot TEXT DEFAULT '',
  created_at TIMESTAMPTZ DEFAULT now(),
  updated_at TIMESTAMPTZ DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_bookings_user ON public.bookings(user_id);
CREATE INDEX IF NOT EXISTS idx_bookings_event ON public.bookings(event_id);
CREATE INDEX IF NOT EXISTS idx_bookings_pay_status ON public.bookings(payment_status, booking_status);
CREATE INDEX IF NOT EXISTS idx_bookings_created ON public.bookings(created_at);

-- ════════════════════════════════════════════════════════════
-- 4. BOOKING ITEMS (price snapshot preserved at booking time)
-- ════════════════════════════════════════════════════════════

CREATE TABLE IF NOT EXISTS public.booking_items (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  booking_id UUID NOT NULL REFERENCES public.bookings(id) ON DELETE CASCADE,
  event_id UUID NOT NULL REFERENCES public.events(id),
  ticket_type_id UUID REFERENCES public.event_ticket_types(id) ON DELETE SET NULL,
  ticket_name TEXT NOT NULL,                  -- snapshot
  age_rule TEXT DEFAULT '',                   -- snapshot
  unit_price NUMERIC(10,2) NOT NULL DEFAULT 0,-- snapshot
  qty INT NOT NULL DEFAULT 1,
  line_total NUMERIC(10,2) NOT NULL DEFAULT 0,
  created_at TIMESTAMPTZ DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_booking_items_booking ON public.booking_items(booking_id);

-- ════════════════════════════════════════════════════════════
-- 5. TICKETS (one row per seat/ticket)
-- ════════════════════════════════════════════════════════════

CREATE TABLE IF NOT EXISTS public.tickets (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  ticket_no TEXT UNIQUE NOT NULL,             -- OD-DN-A82FCK
  qr_value TEXT UNIQUE NOT NULL,              -- secure token encoded in the QR (=== ticket_no, non-guessable)
  booking_id UUID NOT NULL REFERENCES public.bookings(id) ON DELETE CASCADE,
  event_id UUID NOT NULL REFERENCES public.events(id),
  ticket_type_id UUID REFERENCES public.event_ticket_types(id) ON DELETE SET NULL,
  user_id UUID REFERENCES auth.users(id),
  customer_name TEXT NOT NULL,                -- snapshot
  ticket_status TEXT DEFAULT 'active',        -- active | used | cancelled | refunded
  used_at TIMESTAMPTZ,
  used_by UUID REFERENCES auth.users(id),
  created_at TIMESTAMPTZ DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_tickets_event ON public.tickets(event_id, ticket_status);
CREATE INDEX IF NOT EXISTS idx_tickets_booking ON public.tickets(booking_id);
CREATE INDEX IF NOT EXISTS idx_tickets_user ON public.tickets(user_id);
CREATE INDEX IF NOT EXISTS idx_tickets_qr ON public.tickets(qr_value);

-- ════════════════════════════════════════════════════════════
-- 6. EVENT PAYMENT SETTINGS (manual UPI today; gateway-ready)
-- ════════════════════════════════════════════════════════════

CREATE TABLE IF NOT EXISTS public.event_payment_settings (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  event_id UUID NOT NULL UNIQUE REFERENCES public.events(id) ON DELETE CASCADE,
  payment_method TEXT DEFAULT 'gateway',      -- gateway only (Razorpay)
  upi_id TEXT DEFAULT '',
  upi_qr_image TEXT DEFAULT '',
  bank_details TEXT DEFAULT '',
  instructions TEXT DEFAULT '',
  gateway_enabled BOOLEAN DEFAULT true,
  gateway_provider TEXT DEFAULT 'razorpay',
  gateway_merchant_id TEXT DEFAULT '',
  currency TEXT DEFAULT 'INR',
  updated_at TIMESTAMPTZ DEFAULT now()
);

-- ════════════════════════════════════════════════════════════
-- 7. TICKET SCAN LOGS (audit trail for the QR scanner)
-- ════════════════════════════════════════════════════════════

CREATE TABLE IF NOT EXISTS public.ticket_scan_logs (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  ticket_id UUID REFERENCES public.tickets(id) ON DELETE SET NULL,
  event_id UUID,
  scanned_by UUID,
  result TEXT NOT NULL,      -- accepted | already_used | invalid | wrong_event | cancelled | refunded | booking_not_confirmed
  detail TEXT DEFAULT '',
  created_at TIMESTAMPTZ DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_scan_logs_event ON public.ticket_scan_logs(event_id, created_at);
CREATE INDEX IF NOT EXISTS idx_scan_logs_ticket ON public.ticket_scan_logs(ticket_id);

-- ════════════════════════════════════════════════════════════
-- 8. GRANTS
-- ════════════════════════════════════════════════════════════

GRANT SELECT ON public.events TO anon, authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.events TO authenticated;
GRANT SELECT ON public.event_ticket_types TO anon, authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.event_ticket_types TO authenticated;
GRANT SELECT ON public.bookings TO anon, authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.bookings TO authenticated;
GRANT SELECT ON public.booking_items TO anon, authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.booking_items TO authenticated;
GRANT SELECT ON public.tickets TO anon, authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.tickets TO authenticated;
GRANT SELECT ON public.event_payment_settings TO anon, authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.event_payment_settings TO authenticated;
GRANT SELECT ON public.ticket_scan_logs TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.ticket_scan_logs TO authenticated;

-- ════════════════════════════════════════════════════════════
-- 9. RLS
-- ════════════════════════════════════════════════════════════

ALTER TABLE public.events ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.event_ticket_types ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.bookings ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.booking_items ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.tickets ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.event_payment_settings ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.ticket_scan_logs ENABLE ROW LEVEL SECURITY;

-- Shared admin predicate (mirrors the rest of the app)
CREATE OR REPLACE FUNCTION public.event_is_admin() RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT
    auth.role() = 'authenticated'
    AND (
      auth.jwt() ->> 'is_admin' = 'true'
      OR auth.jwt() -> 'user_metadata' ->> 'is_admin' = 'true'
      OR auth.jwt() ->> 'email' = '7398500509@onedistrict.app'
    );
$$;
GRANT EXECUTE ON FUNCTION public.event_is_admin() TO anon, authenticated;

-- events: guests see published events; users additionally see events they
-- booked (past/completed/cancelled events stay visible in "My Tickets").
DROP POLICY IF EXISTS "Guests view active events" ON public.events;
CREATE POLICY "Guests view active events" ON public.events
  FOR SELECT TO anon, authenticated
  USING (status = 'active');

DROP POLICY IF EXISTS "Users view own booked events" ON public.events;
CREATE POLICY "Users view own booked events" ON public.events
  FOR SELECT TO authenticated
  USING (
    status IN ('active', 'completed', 'cancelled')
    AND EXISTS (
      SELECT 1 FROM public.bookings b
      WHERE b.event_id = events.id AND b.user_id = auth.uid()
    )
  );

DROP POLICY IF EXISTS "Admins manage events" ON public.events;
CREATE POLICY "Admins manage events" ON public.events
  FOR ALL TO authenticated
  USING (public.event_is_admin())
  WITH CHECK (public.event_is_admin());

-- ticket types: same visibility as their event
DROP POLICY IF EXISTS "View ticket types of visible events" ON public.event_ticket_types;
CREATE POLICY "View ticket types of visible events" ON public.event_ticket_types
  FOR SELECT TO anon, authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.events e
      WHERE e.id = event_id
        AND (e.status = 'active'
             OR (auth.role() = 'authenticated'
                 AND e.status IN ('active','completed','cancelled')
                 AND EXISTS (
                   SELECT 1 FROM public.bookings b
                   WHERE b.event_id = e.id AND b.user_id = auth.uid()
                 )))
    )
  );

DROP POLICY IF EXISTS "Admins manage ticket types" ON public.event_ticket_types;
CREATE POLICY "Admins manage ticket types" ON public.event_ticket_types
  FOR ALL TO authenticated
  USING (public.event_is_admin())
  WITH CHECK (public.event_is_admin());

-- bookings: owner reads own; admins manage
DROP POLICY IF EXISTS "Users read own bookings" ON public.bookings;
CREATE POLICY "Users read own bookings" ON public.bookings
  FOR SELECT TO authenticated
  USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "Admins manage bookings" ON public.bookings;
CREATE POLICY "Admins manage bookings" ON public.bookings
  FOR ALL TO authenticated
  USING (public.event_is_admin())
  WITH CHECK (public.event_is_admin());

-- booking_items: readable via own booking
DROP POLICY IF EXISTS "Users read own booking items" ON public.booking_items;
CREATE POLICY "Users read own booking items" ON public.booking_items
  FOR SELECT TO authenticated
  USING (
    auth.uid() = (SELECT user_id FROM public.bookings WHERE id = booking_id)
  );

DROP POLICY IF EXISTS "Admins manage booking items" ON public.booking_items;
CREATE POLICY "Admins manage booking items" ON public.booking_items
  FOR ALL TO authenticated
  USING (public.event_is_admin())
  WITH CHECK (public.event_is_admin());

-- tickets: owner reads own; admins manage
DROP POLICY IF EXISTS "Users read own tickets" ON public.tickets;
CREATE POLICY "Users read own tickets" ON public.tickets
  FOR SELECT TO authenticated
  USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "Admins manage tickets" ON public.tickets;
CREATE POLICY "Admins manage tickets" ON public.tickets
  FOR ALL TO authenticated
  USING (public.event_is_admin())
  WITH CHECK (public.event_is_admin());

-- payment settings: published events expose payment instructions
DROP POLICY IF EXISTS "View payment settings of visible events" ON public.event_payment_settings;
CREATE POLICY "View payment settings of visible events" ON public.event_payment_settings
  FOR SELECT TO anon, authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.events e
      WHERE e.id = event_id AND e.status = 'active'
    )
  );

DROP POLICY IF EXISTS "Admins manage payment settings" ON public.event_payment_settings;
CREATE POLICY "Admins manage payment settings" ON public.event_payment_settings
  FOR ALL TO authenticated
  USING (public.event_is_admin())
  WITH CHECK (public.event_is_admin());

-- scan logs: admins only
DROP POLICY IF EXISTS "Admins read scan logs" ON public.ticket_scan_logs;
CREATE POLICY "Admins read scan logs" ON public.ticket_scan_logs
  FOR SELECT TO authenticated
  USING (public.event_is_admin());

DROP POLICY IF EXISTS "Admins insert scan logs" ON public.ticket_scan_logs;
CREATE POLICY "Admins insert scan logs" ON public.ticket_scan_logs
  FOR INSERT TO authenticated
  WITH CHECK (public.event_is_admin());

-- ════════════════════════════════════════════════════════════
-- 10. TRIGGERS (updated_at)
-- ════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION public.event_set_updated_at() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
  NEW.updated_at := now();
  RETURN NEW;
END $$;

DROP TRIGGER IF EXISTS trg_events_updated ON public.events;
CREATE TRIGGER trg_events_updated BEFORE UPDATE ON public.events
  FOR EACH ROW EXECUTE FUNCTION public.event_set_updated_at();

DROP TRIGGER IF EXISTS trg_ett_updated ON public.event_ticket_types;
CREATE TRIGGER trg_ett_updated BEFORE UPDATE ON public.event_ticket_types
  FOR EACH ROW EXECUTE FUNCTION public.event_set_updated_at();

DROP TRIGGER IF EXISTS trg_bookings_updated ON public.bookings;
CREATE TRIGGER trg_bookings_updated BEFORE UPDATE ON public.bookings
  FOR EACH ROW EXECUTE FUNCTION public.event_set_updated_at();

DROP TRIGGER IF EXISTS trg_pay_settings_updated ON public.event_payment_settings;
CREATE TRIGGER trg_pay_settings_updated BEFORE UPDATE ON public.event_payment_settings
  FOR EACH ROW EXECUTE FUNCTION public.event_set_updated_at();

-- ════════════════════════════════════════════════════════════
-- 11. HELPERS
-- ════════════════════════════════════════════════════════════

-- Random ticket suffix (6 chars, no ambiguous I/O/S)
CREATE OR REPLACE FUNCTION public.event_random_code() RETURNS text
LANGUAGE sql AS $$
  SELECT string_agg(
    substr('ABCDEFGHJKLMNPQRSTUVWXYZ0123456789', (floor(random()*34)+1)::int, 1), ''
  ) FROM generate_series(1, 6);
$$;

-- ════════════════════════════════════════════════════════════
-- 12. ADMIN: EVENT CRUD
-- ════════════════════════════════════════════════════════════

-- Safely remove the TEXT-based overload that was created earlier (it caused
-- PGREST203 ambiguity). Keep ONLY the strongly typed version below.
DROP FUNCTION IF EXISTS public.event_upsert_event(
  UUID,TEXT,TEXT,TEXT,TEXT,TEXT,TEXT,TEXT,TEXT,TEXT,TEXT,TEXT,TEXT,TEXT,TEXT,BOOLEAN,INT
);

CREATE OR REPLACE FUNCTION public.event_upsert_event(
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
  p_max_tickets_per_order INT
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
      venue_name, venue_address, location, event_date, start_time, end_time,
      organizer_name, organizer_contact, status, featured_on_home, max_tickets_per_order
    ) VALUES (
      v_code, p_event_name, COALESCE(p_event_type,'other'), COALESCE(p_banner_image,''),
      COALESCE(p_description,''), COALESCE(p_venue_name,''), COALESCE(p_venue_address,''),
      COALESCE(p_location,''), p_event_date, p_start_time, p_end_time,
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

GRANT EXECUTE ON FUNCTION public.event_upsert_event(UUID,TEXT,TEXT,TEXT,TEXT,TEXT,TEXT,TEXT,TEXT,DATE,TIME,TIME,TEXT,TEXT,TEXT,BOOLEAN,INT) TO authenticated;

CREATE OR REPLACE FUNCTION public.event_set_event_status(p_event_id UUID, p_status TEXT)
RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_row RECORD;
BEGIN
  IF NOT public.event_is_admin() THEN RAISE EXCEPTION 'UNAUTHORIZED'; END IF;
  IF p_status NOT IN ('draft','active','inactive','completed','cancelled') THEN
    RAISE EXCEPTION 'INVALID_STATUS';
  END IF;
  UPDATE public.events SET status = p_status WHERE id = p_event_id RETURNING * INTO v_row;
  IF v_row.id IS NULL THEN RAISE EXCEPTION 'EVENT_NOT_FOUND'; END IF;
  RETURN to_jsonb(v_row);
END $$;
GRANT EXECUTE ON FUNCTION public.event_set_event_status(UUID,TEXT) TO authenticated;

CREATE OR REPLACE FUNCTION public.event_delete_event(p_event_id UUID)
RETURNS BOOLEAN LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE
  v_present BOOLEAN;
BEGIN
  IF NOT public.event_is_admin() THEN RAISE EXCEPTION 'UNAUTHORIZED'; END IF;
  SELECT EXISTS (SELECT 1 FROM public.bookings WHERE event_id = p_event_id) INTO v_present;
  IF v_present THEN RAISE EXCEPTION 'EVENT_HAS_BOOKINGS'; END IF;
  DELETE FROM public.events WHERE id = p_event_id;
  RETURN FOUND;
END $$;
GRANT EXECUTE ON FUNCTION public.event_delete_event(UUID) TO authenticated;

-- ════════════════════════════════════════════════════════════
-- 13. ADMIN: TICKET TYPE CRUD
-- ════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION public.event_upsert_ticket_type(
  p_ticket_type_id UUID,
  p_event_id UUID,
  p_name TEXT,
  p_description TEXT,
  p_price NUMERIC,
  p_age_rule TEXT,
  p_total_quantity INT,
  p_max_per_order INT,
  p_active BOOLEAN,
  p_sort_order INT
) RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_row RECORD;
BEGIN
  IF NOT public.event_is_admin() THEN RAISE EXCEPTION 'UNAUTHORIZED'; END IF;
  IF p_ticket_type_id IS NULL THEN
    INSERT INTO public.event_ticket_types (
      event_id, name, description, price, age_rule, total_quantity, sold_quantity, max_per_order, active, sort_order
    ) VALUES (
      p_event_id, p_name, COALESCE(p_description,''), COALESCE(p_price,0), COALESCE(p_age_rule,''),
      COALESCE(p_total_quantity,0), 0, COALESCE(p_max_per_order,5), COALESCE(p_active,true), COALESCE(p_sort_order,0)
    ) RETURNING * INTO v_row;
  ELSE
    UPDATE public.event_ticket_types SET
      name = p_name,
      description = COALESCE(p_description,''),
      price = COALESCE(p_price,0),
      age_rule = COALESCE(p_age_rule,''),
      total_quantity = COALESCE(p_total_quantity,0),
      max_per_order = COALESCE(p_max_per_order,5),
      active = COALESCE(p_active,true),
      sort_order = COALESCE(p_sort_order,0)
    WHERE id = p_ticket_type_id AND event_id = p_event_id
    RETURNING * INTO v_row;
    IF v_row.id IS NULL THEN RAISE EXCEPTION 'TICKET_TYPE_NOT_FOUND'; END IF;
  END IF;
  RETURN to_jsonb(v_row);
END $$;
GRANT EXECUTE ON FUNCTION public.event_upsert_ticket_type(UUID,UUID,TEXT,TEXT,NUMERIC,TEXT,INT,INT,BOOLEAN,INT) TO authenticated;

CREATE OR REPLACE FUNCTION public.event_set_ticket_type_status(p_ticket_type_id UUID, p_active BOOLEAN)
RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_row RECORD;
BEGIN
  IF NOT public.event_is_admin() THEN RAISE EXCEPTION 'UNAUTHORIZED'; END IF;
  UPDATE public.event_ticket_types SET active = p_active WHERE id = p_ticket_type_id RETURNING * INTO v_row;
  IF v_row.id IS NULL THEN RAISE EXCEPTION 'TICKET_TYPE_NOT_FOUND'; END IF;
  RETURN to_jsonb(v_row);
END $$;
GRANT EXECUTE ON FUNCTION public.event_set_ticket_type_status(UUID,BOOLEAN) TO authenticated;

CREATE OR REPLACE FUNCTION public.event_delete_ticket_type(p_ticket_type_id UUID)
RETURNS BOOLEAN LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_sold INT;
BEGIN
  IF NOT public.event_is_admin() THEN RAISE EXCEPTION 'UNAUTHORIZED'; END IF;
  SELECT sold_quantity INTO v_sold FROM public.event_ticket_types WHERE id = p_ticket_type_id;
  IF v_sold IS NULL THEN RAISE EXCEPTION 'TICKET_TYPE_NOT_FOUND'; END IF;
  IF v_sold > 0 THEN RAISE EXCEPTION 'TICKET_TYPE_HAS_SOLD'; END IF;
  DELETE FROM public.event_ticket_types WHERE id = p_ticket_type_id;
  RETURN FOUND;
END $$;
GRANT EXECUTE ON FUNCTION public.event_delete_ticket_type(UUID) TO authenticated;

-- ════════════════════════════════════════════════════════════
-- 14. ADMIN: PAYMENT SETTINGS
-- ════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION public.event_save_payment_settings(
  p_event_id UUID,
  p_payment_method TEXT,
  p_upi_id TEXT,
  p_upi_qr_image TEXT,
  p_bank_details TEXT,
  p_instructions TEXT,
  p_gateway_enabled BOOLEAN,
  p_gateway_provider TEXT,
  p_gateway_merchant_id TEXT
) RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_row RECORD;
BEGIN
  IF NOT public.event_is_admin() THEN RAISE EXCEPTION 'UNAUTHORIZED'; END IF;
  -- Every event is held by the Razorpay gateway. Manual/UPI/bank details are
  -- never accepted, so whatever the caller passes, we always write gateway.
  INSERT INTO public.event_payment_settings (
    event_id, payment_method, upi_id, upi_qr_image, bank_details, instructions,
    gateway_enabled, gateway_provider, gateway_merchant_id
  ) VALUES (
    p_event_id, 'gateway', '', '', '',
    COALESCE(p_instructions,''),
    true, 'razorpay', COALESCE(p_gateway_merchant_id,'')
  )
  ON CONFLICT (event_id) DO UPDATE SET
    payment_method = 'gateway',
    upi_id = '',
    upi_qr_image = '',
    bank_details = '',
    instructions = EXCLUDED.instructions,
    gateway_enabled = true,
    gateway_provider = 'razorpay',
    gateway_merchant_id = EXCLUDED.gateway_merchant_id
  RETURNING * INTO v_row;
  RETURN to_jsonb(v_row);
END $$;
GRANT EXECUTE ON FUNCTION public.event_save_payment_settings(UUID,TEXT,TEXT,TEXT,TEXT,TEXT,BOOLEAN,TEXT,TEXT) TO authenticated;

-- ════════════════════════════════════════════════════════════
-- 15. CUSTOMER: CREATE BOOKING (atomic inventory reservation)
--     p_items: [{"ticket_type_id":"<uuid>","qty":1}]
-- ════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION public.event_create_booking(
  p_event_id UUID,
  p_customer_name TEXT,
  p_mobile TEXT,
  p_email TEXT,
  p_payment_method TEXT,
  p_items JSONB
) RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE
  v_user UUID := auth.uid();
  v_event RECORD;
  v_item JSONB;
  v_tt RECORD;
  v_qty INT;
  v_total_qty INT := 0;
  v_total_amount NUMERIC := 0;
  v_booking_id UUID;
  v_booking_no TEXT;
  v_name TEXT;
  v_line NUMERIC;
  v_ticket_no TEXT;
  v_i INT;
  v_c INT;
BEGIN
  IF v_user IS NULL THEN RAISE EXCEPTION 'LOGIN_REQUIRED'; END IF;
  IF p_items IS NULL OR jsonb_array_length(p_items) = 0 THEN
    RAISE EXCEPTION 'NO_TICKETS_SELECTED';
  END IF;

  SELECT * INTO v_event FROM public.events WHERE id = p_event_id;
  IF v_event.id IS NULL THEN RAISE EXCEPTION 'EVENT_NOT_FOUND'; END IF;
  IF v_event.status <> 'active' THEN RAISE EXCEPTION 'EVENT_NOT_AVAILABLE'; END IF;
  IF v_event.event_date IS NOT NULL AND v_event.event_date < CURRENT_DATE THEN
    RAISE EXCEPTION 'EVENT_NOT_AVAILABLE';
  END IF;

  v_name := COALESCE(NULLIF(trim(p_customer_name),''), 'Customer');
  v_booking_no := 'OD-BK-' || lpad(nextval('public.event_booking_no_seq')::text, 5, '0');

  INSERT INTO public.bookings (
    booking_no, user_id, event_id, customer_name, mobile, email,
    payment_method, payment_status, booking_status
  ) VALUES (
    v_booking_no, v_user, p_event_id, v_name, COALESCE(p_mobile,''),
    COALESCE(NULLIF(p_email,''),''), COALESCE(NULLIF(p_payment_method,''),'gateway'),
    'pending', 'pending'
  ) RETURNING id INTO v_booking_id;

  FOR v_item IN SELECT * FROM jsonb_array_elements(p_items) LOOP
    v_qty := (v_item->>'qty')::int;
    IF v_qty IS NULL OR v_qty < 1 THEN CONTINUE; END IF;

    SELECT * INTO v_tt FROM public.event_ticket_types
      WHERE id = (v_item->>'ticket_type_id')::uuid FOR UPDATE;
    IF v_tt.id IS NULL THEN RAISE EXCEPTION 'TICKET_TYPE_NOT_FOUND'; END IF;
    IF v_tt.event_id <> p_event_id THEN RAISE EXCEPTION 'WRONG_EVENT_TICKET_TYPE'; END IF;
    IF v_tt.active IS NOT TRUE THEN RAISE EXCEPTION 'TICKET_TYPE_UNAVAILABLE: %', v_tt.name; END IF;
    IF v_qty > v_tt.max_per_order THEN RAISE EXCEPTION 'MAX_PER_ORDER: %', v_tt.name; END IF;
    IF v_tt.total_quantity > 0 AND v_tt.sold_quantity + v_qty > v_tt.total_quantity THEN
      RAISE EXCEPTION 'SOLD_OUT: %', v_tt.name;
    END IF;

    v_total_qty := v_total_qty + v_qty;
    IF v_total_qty > COALESCE(v_event.max_tickets_per_order, 10) THEN
      RAISE EXCEPTION 'MAX_TICKETS_PER_ORDER';
    END IF;

    v_line := v_tt.price * v_qty;
    INSERT INTO public.booking_items (booking_id, event_id, ticket_type_id, ticket_name, age_rule, unit_price, qty, line_total)
    VALUES (v_booking_id, p_event_id, v_tt.id, v_tt.name, COALESCE(v_tt.age_rule,''), v_tt.price, v_qty, v_line);
    v_total_amount := v_total_amount + v_line;

    -- one ticket record per quantity
    FOR v_i IN 1..v_qty LOOP
      v_ticket_no := 'OD-' || upper(v_event.event_code) || '-' || public.event_random_code();
      LOOP
        SELECT count(*) INTO v_c FROM public.tickets
          WHERE ticket_no = v_ticket_no OR qr_value = v_ticket_no;
        EXIT WHEN v_c = 0;
        v_ticket_no := 'OD-' || upper(v_event.event_code) || '-' || public.event_random_code();
      END LOOP;
      INSERT INTO public.tickets (ticket_no, qr_value, booking_id, event_id, ticket_type_id, user_id, customer_name, ticket_status)
      VALUES (v_ticket_no, v_ticket_no, v_booking_id, p_event_id, v_tt.id, v_user, v_name, 'active');
    END LOOP;

    UPDATE public.event_ticket_types
      SET sold_quantity = sold_quantity + v_qty
      WHERE id = v_tt.id;
  END LOOP;

  IF v_total_qty = 0 THEN
    DELETE FROM public.tickets WHERE booking_id = v_booking_id;
    DELETE FROM public.booking_items WHERE booking_id = v_booking_id;
    DELETE FROM public.bookings WHERE id = v_booking_id;
    RAISE EXCEPTION 'NO_TICKETS_SELECTED';
  END IF;

  UPDATE public.bookings
    SET total_tickets = v_total_qty, total_amount = v_total_amount
    WHERE id = v_booking_id;

  INSERT INTO public.notifications (title, body, notification_type, recipient_user_id)
  SELECT 'New Ticket Booking', (
      'Booking ' || v_booking_no || ' | ' || v_name || ' | ' || v_total_qty
      || ' tickets | Total ' || v_total_amount || ' (payment pending)'
    ), 'event_booking', id
  FROM auth.users WHERE email = '7398500509@onedistrict.app';

  RETURN jsonb_build_object(
    'booking_id', v_booking_id, 'booking_no', v_booking_no,
    'event_id', p_event_id, 'total_tickets', v_total_qty,
    'total_amount', v_total_amount, 'payment_status', 'pending', 'booking_status', 'pending'
  );
END $$;
GRANT EXECUTE ON FUNCTION public.event_create_booking(UUID,TEXT,TEXT,TEXT,TEXT,JSONB) TO authenticated;

-- ════════════════════════════════════════════════════════════
-- 16. CUSTOMER: SUBMIT PAYMENT EVIDENCE (never self-confirms)
-- ════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION public.event_submit_payment(p_booking_id UUID, p_payment_ref TEXT DEFAULT '')
RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_b RECORD;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'LOGIN_REQUIRED'; END IF;
  SELECT * INTO v_b FROM public.bookings WHERE id = p_booking_id;
  IF v_b.id IS NULL OR v_b.user_id <> auth.uid() THEN RAISE EXCEPTION 'BOOKING_NOT_FOUND'; END IF;
  IF v_b.payment_status <> 'pending' THEN RAISE EXCEPTION 'INVALID_PAYMENT_STATUS: %', v_b.payment_status; END IF;
  IF v_b.booking_status NOT IN ('pending','confirmed') THEN RAISE EXCEPTION 'INVALID_BOOKING_STATUS: %', v_b.booking_status; END IF;

  UPDATE public.bookings
    SET payment_status = 'submitted', payment_ref = COALESCE(p_payment_ref,'')
    WHERE id = p_booking_id;

  INSERT INTO public.notifications (title, body, notification_type, recipient_user_id)
  SELECT 'Payment submitted - verify', (
      'Booking ' || v_b.booking_no || ' | ' || v_b.customer_name
      || ' submitted payment proof. Please verify and confirm.'
    ), 'event_payment', id
  FROM auth.users WHERE email = '7398500509@onedistrict.app';

  RETURN jsonb_build_object('booking_id', p_booking_id, 'payment_status', 'submitted');
END $$;
GRANT EXECUTE ON FUNCTION public.event_submit_payment(UUID,TEXT) TO authenticated;

-- ════════════════════════════════════════════════════════════
-- 17. ADMIN: CONFIRM BOOKING & VERIFY PAYMENT
-- ════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION public.event_confirm_booking(
  p_booking_id UUID,
  p_verify_payment BOOLEAN,
  p_confirm BOOLEAN
) RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE
  v_b RECORD;
  v_pay TEXT;
  v_book TEXT;
  v_user UUID;
BEGIN
  IF NOT public.event_is_admin() THEN RAISE EXCEPTION 'UNAUTHORIZED'; END IF;
  SELECT * INTO v_b FROM public.bookings WHERE id = p_booking_id;
  IF v_b.id IS NULL THEN RAISE EXCEPTION 'BOOKING_NOT_FOUND'; END IF;

  v_pay := v_b.payment_status;
  IF p_verify_payment AND v_b.booking_status <> 'cancelled' THEN
    IF v_b.payment_status NOT IN ('pending','submitted') THEN
      RAISE EXCEPTION 'INVALID_PAYMENT_STATUS: %', v_b.payment_status;
    END IF;
    v_pay := 'verified';
  END IF;

  v_book := v_b.booking_status;
  IF p_confirm AND v_b.booking_status = 'pending' THEN
    v_book := 'confirmed';
  END IF;

  UPDATE public.bookings
    SET payment_status = v_pay, booking_status = v_book
    WHERE id = p_booking_id;

  v_user := v_b.user_id;
  IF v_user IS NOT NULL THEN
    INSERT INTO public.notifications (title, body, notification_type, recipient_user_id)
    VALUES ('Booking ' || v_b.booking_no || (CASE WHEN v_book = 'confirmed' THEN ' confirmed' ELSE '' END),
            'Your booking is ' || v_book || '. Payment: ' || v_pay || '. Show your QR ticket at the entrance.',
            'event_booking', v_user);
  END IF;

  RETURN jsonb_build_object('booking_id', p_booking_id, 'booking_status', v_book, 'payment_status', v_pay);
END $$;
GRANT EXECUTE ON FUNCTION public.event_confirm_booking(UUID,BOOLEAN,BOOLEAN) TO authenticated;

-- ════════════════════════════════════════════════════════════
-- 18. ADMIN: CANCEL BOOKING (frees inventory)
-- ════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION public.event_cancel_booking(p_booking_id UUID)
RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE
  v_b RECORD;
  v_cancelled INT;
  v_user UUID;
BEGIN
  IF NOT public.event_is_admin() THEN RAISE EXCEPTION 'UNAUTHORIZED'; END IF;
  SELECT * INTO v_b FROM public.bookings WHERE id = p_booking_id;
  IF v_b.id IS NULL THEN RAISE EXCEPTION 'BOOKING_NOT_FOUND'; END IF;
  IF v_b.booking_status IN ('cancelled','completed') THEN RAISE EXCEPTION 'INVALID_TRANSITION'; END IF;

  UPDATE public.tickets SET ticket_status = 'cancelled'
    WHERE booking_id = p_booking_id AND ticket_status = 'active';
  GET DIAGNOSTICS v_cancelled = ROW_COUNT;

  -- free inventory for cancelled active tickets (GREATEST guards against drift)
  UPDATE public.event_ticket_types tt
  SET sold_quantity = GREATEST(sold_quantity - cfg.cnt, 0)
  FROM (
    SELECT ticket_type_id, count(*) AS cnt
    FROM public.tickets
    WHERE booking_id = p_booking_id AND ticket_status = 'cancelled'
    GROUP BY ticket_type_id
  ) cfg
  WHERE tt.id = cfg.ticket_type_id;

  UPDATE public.bookings SET booking_status = 'cancelled' WHERE id = p_booking_id;

  v_user := v_b.user_id;
  IF v_user IS NOT NULL THEN
    INSERT INTO public.notifications (title, body, notification_type, recipient_user_id)
    VALUES ('Booking ' || v_b.booking_no || ' cancelled',
            'Your booking for ' || v_b.event_id || ' has been cancelled by the organizer.',
            'event_booking', v_user);
  END IF;

  RETURN jsonb_build_object('booking_id', p_booking_id, 'booking_status', 'cancelled', 'cancelled_tickets', v_cancelled);
END $$;
GRANT EXECUTE ON FUNCTION public.event_cancel_booking(UUID) TO authenticated;

-- ════════════════════════════════════════════════════════════
-- 19. ADMIN: REFUND
-- ════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION public.event_refund_booking(p_booking_id UUID)
RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE
  v_b RECORD;
  v_user UUID;
  v_cfg RECORD;
BEGIN
  IF NOT public.event_is_admin() THEN RAISE EXCEPTION 'UNAUTHORIZED'; END IF;
  SELECT * INTO v_b FROM public.bookings WHERE id = p_booking_id;
  IF v_b.id IS NULL THEN RAISE EXCEPTION 'BOOKING_NOT_FOUND'; END IF;
  IF v_b.booking_status = 'completed' THEN RAISE EXCEPTION 'INVALID_TRANSITION'; END IF;

  -- Free inventory EXACTLY ONCE per booking. Only tickets that are still
  -- ACTIVE right now currently hold reserved inventory — tickets that were
  -- cancelled earlier already released their inventory, so refunding them
  -- again must NOT double-release. GREATEST(...) guards against drift.
  FOR v_cfg IN
    SELECT ticket_type_id, count(*) AS cnt
    FROM public.tickets
    WHERE booking_id = p_booking_id AND ticket_status = 'active'
    GROUP BY ticket_type_id
  LOOP
    UPDATE public.event_ticket_types tt
      SET sold_quantity = GREATEST(sold_quantity - v_cfg.cnt, 0)
      WHERE id = v_cfg.ticket_type_id;
  END LOOP;

  UPDATE public.tickets SET ticket_status = 'refunded'
    WHERE booking_id = p_booking_id AND ticket_status IN ('active','cancelled');

  UPDATE public.bookings SET payment_status = 'refunded', booking_status = 'cancelled' WHERE id = p_booking_id;

  v_user := v_b.user_id;
  IF v_user IS NOT NULL THEN
    INSERT INTO public.notifications (title, body, notification_type, recipient_user_id)
    VALUES ('Booking ' || v_b.booking_no || ' refunded',
            'Your payment for ' || v_b.booking_no || ' has been refunded.',
            'event_booking', v_user);
  END IF;

  RETURN jsonb_build_object('booking_id', p_booking_id, 'payment_status', 'refunded', 'booking_status', 'cancelled');
END $$;
GRANT EXECUTE ON FUNCTION public.event_refund_booking(UUID) TO authenticated;

-- ════════════════════════════════════════════════════════════
-- 20. SCANNER: LOOKUP QR  (read-only; used before redeem)
--     Returns the ticket as parseable JSON for the app + an actionable
--     scan_result so the admin UI can react without a second round-trip.
-- ════════════════════════════════════════════════════════════

-- Shared helper: renders a full ticket (with nested event / ticket type /
-- booking) the way the app's Ticket.fromMap expects. Used by both lookup
-- and redeem so scanner screens always receive complete, consistent data.
CREATE OR REPLACE FUNCTION public.event_ticket_json(p_ticket_id UUID)
RETURNS JSONB LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT jsonb_build_object(
    'id', t.id,
    'ticket_no', t.ticket_no,
    'qr_value', t.qr_value,
    'booking_id', t.booking_id,
    'event_id', t.event_id,
    'ticket_type_id', t.ticket_type_id,
    'user_id', t.user_id,
    'customer_name', t.customer_name,
    'ticket_status', t.ticket_status,
    'used_at', t.used_at,
    'used_by', t.used_by,
    'booking_no', b.booking_no,
    'events', jsonb_build_object(
      'id', e.id,
      'event_code', e.event_code,
      'event_name', e.event_name,
      'event_type', e.event_type,
      'banner_image', e.banner_image,
      'description', e.description,
      'venue_name', e.venue_name,
      'venue_address', e.venue_address,
      'location', e.location,
      'event_date', e.event_date,
      'start_time', e.start_time,
      'end_time', e.end_time,
      'organizer_name', e.organizer_name,
      'organizer_contact', e.organizer_contact,
      'status', e.status,
      'featured_on_home', e.featured_on_home,
      'max_tickets_per_order', e.max_tickets_per_order
    ),
    'ticket_types', jsonb_build_object(
      'id', tt.id,
      'name', tt.name,
      'price', tt.price,
      'age_rule', tt.age_rule,
      'active', tt.active
    ),
    'bookings', jsonb_build_object(
      'booking_no', b.booking_no,
      'booking_status', b.booking_status,
      'payment_status', b.payment_status,
      'customer_name', b.customer_name,
      'mobile', b.mobile
    )
  )
  FROM public.tickets t
  JOIN public.events e ON e.id = t.event_id
  JOIN public.bookings b ON b.id = t.booking_id
  LEFT JOIN public.event_ticket_types tt ON tt.id = t.ticket_type_id
  WHERE t.id = p_ticket_id
$$;
GRANT EXECUTE ON FUNCTION public.event_ticket_json(UUID) TO authenticated;

CREATE OR REPLACE FUNCTION public.event_lookup_qr(p_qr_value TEXT, p_event_id UUID DEFAULT NULL)
RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE
  v_t RECORD;
  v_res TEXT;
  v_msg TEXT;
BEGIN
  IF NOT public.event_is_admin() THEN RAISE EXCEPTION 'UNAUTHORIZED'; END IF;

  SELECT t.id, t.ticket_no, t.ticket_status, t.used_at, t.event_id,
         b.booking_no, b.booking_status, b.payment_status, b.customer_name,
         tt.name AS ticket_type_name, tt.price
  INTO v_t
  FROM public.tickets t
  JOIN public.bookings b ON b.id = t.booking_id
  LEFT JOIN public.event_ticket_types tt ON tt.id = t.ticket_type_id
  WHERE t.qr_value = p_qr_value
  LIMIT 1;

  IF v_t.id IS NULL THEN
    INSERT INTO public.ticket_scan_logs (scanned_by, result, detail)
    VALUES (auth.uid(), 'invalid', 'QR ' || coalesce(p_qr_value,'') || ' not found');
    RETURN jsonb_build_object('scan_result', 'invalid', 'message', 'This ticket could not be verified.');
  END IF;

  IF p_event_id IS NOT NULL AND v_t.event_id <> p_event_id THEN
    INSERT INTO public.ticket_scan_logs (ticket_id, event_id, scanned_by, result, detail)
    VALUES (v_t.id, p_event_id, auth.uid(), 'wrong_event', v_t.ticket_no);
    RETURN jsonb_build_object('scan_result', 'wrong_event', 'message', 'Ticket belongs to a different event.',
      'ticket', public.event_ticket_json(v_t.id));
  END IF;

  -- Classify for entry like the redeem function does, so an unconfirmed
  -- booking is never advertised as a cleanly "valid" ticket.
  IF v_t.booking_status <> 'confirmed' THEN
    v_res := 'booking_not_confirmed'; v_msg := 'Payment not verified. Booking is pending.';
  ELSIF v_t.ticket_status = 'active' THEN
    v_res := 'active'; v_msg := 'Valid ticket.';
  ELSIF v_t.ticket_status = 'used' THEN
    v_res := 'already_used'; v_msg := 'This ticket was already used.';
  ELSIF v_t.ticket_status = 'cancelled' THEN
    v_res := 'cancelled'; v_msg := 'Ticket was cancelled.';
  ELSIF v_t.ticket_status = 'refunded' THEN
    v_res := 'refunded'; v_msg := 'Ticket was refunded.';
  ELSE
    v_res := 'invalid'; v_msg := 'This ticket could not be verified.';
  END IF;

  INSERT INTO public.ticket_scan_logs (ticket_id, event_id, scanned_by, result, detail)
  VALUES (v_t.id, v_t.event_id, auth.uid(), v_res, v_t.ticket_no);

  RETURN jsonb_build_object('scan_result', v_res, 'message', v_msg,
    'used_at', v_t.used_at, 'ticket', public.event_ticket_json(v_t.id));
END $$;
GRANT EXECUTE ON FUNCTION public.event_lookup_qr(TEXT,UUID) TO authenticated;

-- ════════════════════════════════════════════════════════════
-- 21. SCANNER: ATOMIC REDEMPTION (double-scan safe)
--     Only ONE concurrent "active → used" transition can win.
-- ════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION public.event_mark_ticket_used(p_ticket_id UUID)
RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE
  v_t RECORD;
  v_updated UUID;
  v_now TIMESTAMPTZ := now();
  v_res TEXT;
BEGIN
  IF NOT public.event_is_admin() THEN RAISE EXCEPTION 'UNAUTHORIZED'; END IF;

  SELECT t.id, t.ticket_no, t.ticket_status, t.used_at, t.event_id, t.booking_id,
         b.booking_status, b.customer_name
  INTO v_t
  FROM public.tickets t
  JOIN public.bookings b ON b.id = t.booking_id
  WHERE t.id = p_ticket_id;

  IF v_t.id IS NULL THEN
    INSERT INTO public.ticket_scan_logs (scanned_by, result, detail)
    VALUES (auth.uid(), 'invalid', 'Ticket id not found');
    RETURN jsonb_build_object('scan_result', 'invalid', 'message', 'This ticket could not be verified.');
  END IF;

  IF v_t.booking_status <> 'confirmed' OR v_t.ticket_status <> 'active' THEN
    -- not redeemable right now; classify precisely
    IF v_t.booking_status <> 'confirmed' THEN v_res := 'booking_not_confirmed';
    ELSIF v_t.ticket_status = 'used' THEN v_res := 'already_used';
    ELSIF v_t.ticket_status = 'cancelled' THEN v_res := 'cancelled';
    ELSIF v_t.ticket_status = 'refunded' THEN v_res := 'refunded';
    ELSE v_res := 'invalid';
    END IF;
    INSERT INTO public.ticket_scan_logs (ticket_id, event_id, scanned_by, result, detail)
    VALUES (v_t.id, v_t.event_id, auth.uid(), v_res, v_t.ticket_no);
    RETURN jsonb_build_object('scan_result', v_res,
      'used_at', v_t.used_at, 'ticket', public.event_ticket_json(v_t.id));
  END IF;

  -- ATOMIC guard: only an `active` ticket can flip to `used`. If two scanners
  -- race, exactly one UPDATE matches and returns the row; the loser gets NULL.
  UPDATE public.tickets
     SET ticket_status = 'used', used_at = v_now, used_by = auth.uid()
   WHERE id = p_ticket_id AND ticket_status = 'active'
   RETURNING id INTO v_updated;

  IF v_updated IS NOT NULL THEN
    INSERT INTO public.ticket_scan_logs (ticket_id, event_id, scanned_by, result, detail)
    VALUES (v_t.id, v_t.event_id, auth.uid(), 'accepted', v_t.ticket_no);
    RETURN jsonb_build_object('scan_result', 'accepted', 'used_at', v_now,
      'ticket', public.event_ticket_json(v_t.id));
  END IF;

  -- lost the race: another scanner already changed the status
  SELECT ticket_status INTO v_res FROM public.tickets WHERE id = p_ticket_id;
  IF v_res IS NULL THEN v_res := 'invalid';
  ELSIF v_res NOT IN ('cancelled','refunded') THEN v_res := 'already_used';
  END IF;

  INSERT INTO public.ticket_scan_logs (ticket_id, event_id, scanned_by, result, detail)
  VALUES (v_t.id, v_t.event_id, auth.uid(), v_res, v_t.ticket_no);
  RETURN jsonb_build_object('scan_result', v_res,
    'used_at', (SELECT used_at FROM public.tickets WHERE id = p_ticket_id),
    'ticket', public.event_ticket_json(v_t.id));
END $$;
GRANT EXECUTE ON FUNCTION public.event_mark_ticket_used(UUID) TO authenticated;

-- ════════════════════════════════════════════════════════════
-- 22. ADMIN: DASHBOARD STATS
-- ════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION public.event_admin_dashboard_stats()
RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_res JSONB;
BEGIN
  IF NOT public.event_is_admin() THEN RAISE EXCEPTION 'UNAUTHORIZED'; END IF;
  SELECT jsonb_build_object(
    'events', (SELECT count(*) FROM public.events),
    'active_events', (SELECT count(*) FROM public.events WHERE status = 'active'),
    'bookings', (SELECT count(*) FROM public.bookings),
    'pending_bookings', (SELECT count(*) FROM public.bookings WHERE booking_status = 'pending'),
    'confirmed_bookings', (SELECT count(*) FROM public.bookings WHERE booking_status = 'confirmed'),
    'today_bookings', (SELECT count(*) FROM public.bookings WHERE created_at::date = CURRENT_DATE),
    'tickets_sold', (SELECT count(*) FROM public.tickets WHERE booking_id IN (SELECT id FROM public.bookings WHERE booking_status <> 'cancelled')),
    'tickets_used', (SELECT count(*) FROM public.tickets WHERE ticket_status = 'used'),
    'revenue', (SELECT COALESCE(sum(total_amount),0) FROM public.bookings WHERE booking_status = 'confirmed' AND payment_status = 'verified')
  ) INTO v_res;
  RETURN v_res;
END $$;
GRANT EXECUTE ON FUNCTION public.event_admin_dashboard_stats() TO authenticated;

-- ════════════════════════════════════════════════════════════
-- 23. ADMIN: REPORTS
-- ════════════════════════════════════════════════════════════

-- Remove the TEXT-based overload (same PGREST203 guard as event_upsert_event);
-- keep ONLY the strongly typed version with DATE params.
DROP FUNCTION IF EXISTS public.event_admin_reports(UUID, TEXT, TEXT);

CREATE OR REPLACE FUNCTION public.event_admin_reports(p_event_id UUID DEFAULT NULL, p_from DATE DEFAULT NULL, p_to DATE DEFAULT NULL)
RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_res JSONB;
BEGIN
  IF NOT public.event_is_admin() THEN RAISE EXCEPTION 'UNAUTHORIZED'; END IF;

  SELECT jsonb_build_object(
    'overview', jsonb_build_object(
      'events', (SELECT count(*) FROM public.events),
      'total_tickets', (SELECT count(*) FROM public.tickets),
      'tickets_sold', (SELECT count(*) FROM public.tickets WHERE booking_id IN (SELECT id FROM public.bookings WHERE booking_status <> 'cancelled')),
      'tickets_used', (SELECT count(*) FROM public.tickets WHERE ticket_status = 'used'),
      'tickets_remaining', (SELECT count(*) FROM public.tickets WHERE ticket_status = 'active' AND booking_id IN (SELECT id FROM public.bookings WHERE booking_status <> 'cancelled')),
      'cancelled_tickets', (SELECT count(*) FROM public.tickets WHERE ticket_status IN ('cancelled','refunded')),
      'revenue', (SELECT COALESCE(sum(total_amount),0) FROM public.bookings WHERE booking_status = 'confirmed' AND payment_status = 'verified')
    ),
    'per_event', COALESCE((
      SELECT jsonb_agg(jsonb_build_object(
        'event_id', e.id, 'event_name', e.event_name, 'event_code', e.event_code,
        'status', e.status, 'event_date', e.event_date,
        'bookings', (SELECT count(*) FROM public.bookings b WHERE b.event_id = e.id),
        'tickets', (SELECT count(*) FROM public.tickets t WHERE t.event_id = e.id),
        'used', (SELECT count(*) FROM public.tickets t WHERE t.event_id = e.id AND t.ticket_status = 'used'),
        'revenue', COALESCE((SELECT sum(total_amount) FROM public.bookings b WHERE b.event_id = e.id AND b.booking_status = 'confirmed' AND b.payment_status = 'verified'),0),
        -- NULL total_quantity means UNLIMITED type → remaining shown as NULL
        -- so the app renders "Unlimited" instead of a bogus negative sum.
        'remaining', (SELECT CASE WHEN count(ticket_type_id) = 0 THEN NULL
                       WHEN bool_and(total_quantity = 0) THEN NULL
                       ELSE GREATEST(sum(total_quantity) - sum(sold_quantity), 0) END
                       FROM public.event_ticket_types tt WHERE tt.event_id = e.id)
      ) ORDER BY e.event_date DESC)
      FROM public.events e
      LEFT JOIN public.event_ticket_types tt ON tt.event_id = e.id
      WHERE p_event_id IS NULL OR e.id = p_event_id
      GROUP BY e.id, e.event_name, e.event_code, e.status, e.event_date
    ), '[]'::jsonb),
    'per_ticket_type', COALESCE((
      SELECT jsonb_agg(jsonb_build_object(
        'ticket_type_id', tt.id, 'name', tt.name, 'price', tt.price, 'age_rule', tt.age_rule,
        'event_id', tt.event_id, 'event_name', e.event_name,
        'total_quantity', tt.total_quantity, 'sold_quantity', tt.sold_quantity,
        'remaining', GREATEST(tt.total_quantity - tt.sold_quantity, 0),
        'revenue', tt.sold_quantity * tt.price
      ) ORDER BY e.event_name, tt.sort_order)
      FROM public.event_ticket_types tt
      JOIN public.events e ON e.id = tt.event_id
      WHERE (p_event_id IS NULL OR tt.event_id = p_event_id)
    ), '[]'::jsonb),
    'per_date', COALESCE((
      SELECT jsonb_agg(jsonb_build_object(
        'date', b.created_at::date, 'bookings', count(*),
        'tickets', COALESCE(sum(b.total_tickets),0), 'revenue', COALESCE(sum(b.total_amount),0)
      ) ORDER BY b.created_at::date DESC)
      FROM public.bookings b
      WHERE (p_event_id IS NULL OR b.event_id = p_event_id)
        AND (p_from IS NULL OR b.created_at::date >= p_from)
        AND (p_to IS NULL OR b.created_at::date <= p_to)
      GROUP BY b.created_at::date
    ), '[]'::jsonb)
  ) INTO v_res;
  RETURN v_res;
END $$;
GRANT EXECUTE ON FUNCTION public.event_admin_reports(UUID,DATE,DATE) TO authenticated;

-- ════════════════════════════════════════════════════════════
-- 24. SEED DATA — DANDIYA NIGHT (first event; fully editable)
--     Admins can create any future event without code changes.
-- ════════════════════════════════════════════════════════════

INSERT INTO public.events (
  event_code, event_name, event_type, description,
  venue_name, venue_address, location, event_date, start_time, end_time,
  organizer_name, organizer_contact, status, max_tickets_per_order
) VALUES (
  'DN', 'Dandiya Night', 'dandiya',
  'Join us for a memorable evening of Dandiya, music and celebration. Dance to the beats of Garba and Dandiya with family and friends.',
  'Ranai Basti, Balrampur', 'Ranai Basti, Balrampur, Uttar Pradesh', 'Balrampur',
  NULL, NULL, NULL,
  'OneDistrict', '7398500509', 'active', 10
)
ON CONFLICT (event_code) DO NOTHING;

INSERT INTO public.event_ticket_types (event_id, name, description, price, age_rule, total_quantity, sold_quantity, max_per_order, active, sort_order)
SELECT e.id, 'Girls 10 years or below', 'Girls aged 10 years or below', 99, 'Girls 10 years or below', 100, 0, 5, true, 1
FROM public.events e WHERE e.event_code = 'DN'
ON CONFLICT (event_id, name) DO NOTHING;

INSERT INTO public.event_ticket_types (event_id, name, description, price, age_rule, total_quantity, sold_quantity, max_per_order, active, sort_order)
SELECT e.id, 'Girls above 10 years', 'Girls above 10 years of age', 149, 'Girls above 10 years', 200, 0, 5, true, 2
FROM public.events e WHERE e.event_code = 'DN'
ON CONFLICT (event_id, name) DO NOTHING;

INSERT INTO public.event_payment_settings (event_id, payment_method, instructions)
SELECT e.id, 'gateway', ''
FROM public.events e WHERE e.event_code = 'DN'
ON CONFLICT (event_id) DO NOTHING;

-- Optional: create a Home-screen event banner for Dandiya Night.
-- Insert the banner image via Admin → Banner Manager (Link type: Event).
-- INSERT INTO public.banners (image_url, title, link_type, event_id, sort_order, active)
-- SELECT '', 'DANDIYA NIGHT - BOOK YOUR TICKET', 'event', e.id, 1, true
-- FROM public.events e WHERE e.event_code = 'DN' ON CONFLICT DO NOTHING;

-- ════════════════════════════════════════════════════════════════════════
-- MIGRATION: Razorpay is the ONLY payment method for every event.
--   * Existing events → payment settings forced to gateway/razorpay.
--   * New bookings default to 'gateway' (table defaults above).
-- Historical bookings keep their original payment_method for audit, but new
-- bookings are always gateway-held.
-- ════════════════════════════════════════════════════════════════════════

UPDATE public.event_payment_settings
SET payment_method = 'gateway',
    upi_id = '',
    upi_qr_image = '',
    bank_details = '',
    gateway_enabled = true,
    gateway_provider = 'razorpay',
    updated_at = now();

-- Any event missing a payment-settings row gets a gateway row now.
INSERT INTO public.event_payment_settings (event_id, payment_method, gateway_enabled, gateway_provider)
SELECT e.id, 'gateway', true, 'razorpay'
FROM public.events e
LEFT JOIN public.event_payment_settings s ON s.event_id = e.id
WHERE s.id IS NULL
ON CONFLICT (event_id) DO UPDATE SET
  payment_method = 'gateway',
  gateway_enabled = true,
  gateway_provider = 'razorpay',
  updated_at = now();