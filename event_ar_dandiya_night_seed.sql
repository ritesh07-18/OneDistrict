-- ============================================================
-- AR PRESENTS DANDIYA NIGHT  (OneDistrict event seed)
-- ------------------------------------------------------------
-- Event.....: AR presents Dandiya Night
-- Date......: 14 October 2026, 7:00 PM onwards
-- Venue.....: Ashok's Stay & Banquet, Ashok Singh Kothi,
--             Opposite Titu Cinema, Civil Lines, Balrampur 271201
-- Tickets...: Ladies ₹699 · Kids (6-11 years) ₹499
--             Children below 5 years free (mentioned in description).
--             Food & Dandiya sticks included.
--             100 tickets available (per category, editable)
-- Organizers: Anshu 9161873793 · Reshma 9834934173
-- ------------------------------------------------------------
-- Safe to re-run. Never overwrites admin edits on the event row
-- itself (status/publish state) and never touches sold_quantity.
-- After running once, edit everything from the admin panel:
--   Admin → Events & Tickets → Manage Events → tap the event
--   (ticket types, prices, age rules & stock live there).
-- ============================================================

DO $$
DECLARE
  v_event_id UUID;
BEGIN

  -- 1. EVENT (create only if event_code 'AR' is not taken)
  INSERT INTO public.events (
    event_code, event_name, event_type, banner_image, description,
    venue_name, venue_address, location,
    event_date, start_time, end_time,
    organizer_name, organizer_contact,
    status, featured_on_home, max_tickets_per_order
  ) VALUES (
    'AR',
    'AR presents Dandiya Night',
    'dandiya',
    '',
    E'Dandiya Night\nFood & Dandiya sticks included\nChildren below 5 years enter free',
    'Ashok''s Stay & Banquet',
    'Ashok Singh Kothi, Opposite Titu Cinema, Civil Lines, Balrampur 271201',
    'Civil Lines, Balrampur',
    DATE '2026-10-14',
    TIME '19:00:00',
    NULL,
    'Anshu & Reshma',
    'Anshu: 9161873793, Reshma: 9834934173',
    'draft',
    false,
    10
  )
  ON CONFLICT (event_code) DO NOTHING;

  SELECT id INTO v_event_id FROM public.events WHERE event_code = 'AR';
  IF v_event_id IS NULL THEN
    RAISE EXCEPTION 'AR: event_code "AR" could not be created (check for a conflicting row)';
  END IF;

  -- 2. TICKET TYPES (upsert by unique event_id + name; sold_quantity is
  --    never reset, admin edits to active/qty are applied on re-run)
  INSERT INTO public.event_ticket_types (
    event_id, name, description, price, age_rule,
    total_quantity, max_per_order, active, sort_order
  ) VALUES
    (v_event_id, 'Ladies', '', 699.00, '', 100, 10, true, 1),
    (v_event_id, 'Kids (6-11 years)', '', 499.00, 'Kids age 6-11 years', 100, 10, true, 2)
  ON CONFLICT (event_id, name) DO UPDATE SET
    description = EXCLUDED.description,
    price = EXCLUDED.price,
    age_rule = EXCLUDED.age_rule,
    total_quantity = EXCLUDED.total_quantity,
    max_per_order = EXCLUDED.max_per_order,
    active = EXCLUDED.active,
    sort_order = EXCLUDED.sort_order;

  -- 3. PAYMENT SETTINGS (force ONLINE PAYMENT on — every event is held by the
  --    Razorpay gateway; re-running this re-enables it even if it was off)
  INSERT INTO public.event_payment_settings (
    event_id, payment_method, upi_id, upi_qr_image, bank_details,
    instructions, gateway_enabled, gateway_provider, gateway_merchant_id, currency
  ) VALUES (
    v_event_id, 'gateway', '', '', '',
    '', true, 'razorpay', '', 'INR'
  )
  ON CONFLICT (event_id) DO UPDATE SET
    payment_method = 'gateway',
    gateway_enabled = true,
    gateway_provider = 'razorpay',
    currency = 'INR',
    updated_at = now();

END $$;