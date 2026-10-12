-- ============================================================
-- GROCERY ORDERING & DELIVERY SYSTEM — V1
-- OneDistrict.x Balrampur single store, architected for multi-store.
-- Run this entire file in Supabase SQL Editor. Safe to re-run.
--
-- BUILD http://localization/gra — extends the existing grocery module.
-- ============================================================

-- ════════════════════════════════════════════════════════════
-- 0. EXTEND EXISTING TABLES (keep compatibility with old module)
-- ════════════════════════════════════════════════════════════

ALTER TABLE grocery_shops ADD COLUMN IF NOT EXISTS store_owner_id UUID REFERENCES auth.users(id);
ALTER TABLE grocery_shops ADD COLUMN IF NOT EXISTS operating_status TEXT DEFAULT 'open';      -- open | closed | temporarily_unavailable
ALTER TABLE grocery_shops ADD COLUMN IF NOT EXISTS next_open_time TEXT DEFAULT '';
ALTER TABLE grocery_shops ADD COLUMN IF NOT EXISTS latitude DOUBLE PRECISION;
ALTER TABLE grocery_shops ADD COLUMN IF NOT EXISTS longitude DOUBLE PRECISION;
ALTER TABLE grocery_shops ADD COLUMN IF NOT EXISTS service_radius_km NUMERIC(6,2) DEFAULT 5;
ALTER TABLE grocery_shops ADD COLUMN IF NOT EXISTS delivery_available BOOLEAN DEFAULT true;
ALTER TABLE grocery_shops ADD COLUMN IF NOT EXISTS delivery_info TEXT DEFAULT '';
ALTER TABLE grocery_shops ADD COLUMN IF NOT EXISTS expected_delivery_window TEXT DEFAULT 'Same-day delivery';
ALTER TABLE grocery_shops ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ DEFAULT now();

ALTER TABLE grocery_products ADD COLUMN IF NOT EXISTS category_id BIGINT;
ALTER TABLE grocery_products ADD COLUMN IF NOT EXISTS subcategory_id BIGINT;
ALTER TABLE grocery_products ADD COLUMN IF NOT EXISTS brand TEXT DEFAULT '';
ALTER TABLE grocery_products ADD COLUMN IF NOT EXISTS is_available BOOLEAN DEFAULT true;      -- replaceable availability switch
ALTER TABLE grocery_products ADD COLUMN IF NOT EXISTS is_hidden BOOLEAN DEFAULT false;        -- hide without deleting
ALTER TABLE grocery_products ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ DEFAULT now();

UPDATE grocery_products SET is_available = COALESCE(in_stock, true) WHERE is_available IS NULL;

-- ════════════════════════════════════════════════════════════
-- 1. CATEGORY / SUBCATEGORY TAXONOMY (per store)
-- ════════════════════════════════════════════════════════════

CREATE TABLE IF NOT EXISTS grocery_categories (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  store_id BIGINT NOT NULL REFERENCES grocery_shops(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  sort_order INT DEFAULT 0,
  created_at TIMESTAMPTZ DEFAULT now()
);

CREATE TABLE IF NOT EXISTS grocery_subcategories (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  category_id BIGINT NOT NULL REFERENCES grocery_categories(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  sort_order INT DEFAULT 0,
  created_at TIMESTAMPTZ DEFAULT now()
);

ALTER TABLE grocery_products
  ADD CONSTRAINT fk_product_category FOREIGN KEY (category_id) REFERENCES grocery_categories(id) ON DELETE SET NULL,
  ADD CONSTRAINT fk_product_subcategory FOREIGN KEY (subcategory_id) REFERENCES grocery_subcategories(id) ON DELETE SET NULL;

ALTER TABLE grocery_categories ENABLE ROW LEVEL SECURITY;
ALTER TABLE grocery_subcategories ENABLE ROW LEVEL SECURITY;

-- Public read
DROP POLICY IF EXISTS "Anyone can read categories" ON grocery_categories;
CREATE POLICY "Anyone can read categories" ON grocery_categories FOR SELECT USING (true);
DROP POLICY IF EXISTS "Anyone can read subcategories" ON grocery_subcategories;
CREATE POLICY "Anyone can read subcategories" ON grocery_subcategories FOR SELECT USING (true);

-- Store owner / admins manage their own categories
DROP POLICY IF EXISTS "Staff manage categories" ON grocery_categories;
CREATE POLICY "Staff manage categories" ON grocery_categories
  FOR ALL USING (
    auth.role() = 'authenticated' AND (
      auth.jwt() ->> 'is_admin' = 'true'
      OR auth.jwt() ->> 'email' = '7398500509@onedistrict.app'
      OR auth.uid() IN (SELECT store_owner_id FROM grocery_shops WHERE id = store_id)
    )
  );
DROP POLICY IF EXISTS "Staff manage subcategories" ON grocery_subcategories;
CREATE POLICY "Staff manage subcategories" ON grocery_subcategories
  FOR ALL USING (
    auth.role() = 'authenticated' AND (
      auth.jwt() ->> 'is_admin' = 'true'
      OR auth.jwt() ->> 'email' = '7398500509@onedistrict.app'
      OR auth.uid() IN (SELECT store_owner_id FROM grocery_shops WHERE id = (SELECT store_id FROM grocery_categories WHERE id = category_id))
    )
  );

-- ════════════════════════════════════════════════════════════
-- 2. ORDERS
-- ════════════════════════════════════════════════════════════

CREATE TABLE IF NOT EXISTS grocery_orders (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  order_no TEXT UNIQUE,
  customer_id UUID REFERENCES auth.users(id),
  store_id BIGINT NOT NULL REFERENCES grocery_shops(id),
  order_type TEXT DEFAULT 'normal',               -- normal | large
  customer_name TEXT NOT NULL,
  customer_phone TEXT NOT NULL,
  subtotal NUMERIC(10,2) DEFAULT 0,               -- after any item-level changes
  delivery_charge NUMERIC(10,2) DEFAULT 0,
  total NUMERIC(10,2) DEFAULT 0,
  delivery_address TEXT DEFAULT '',
  delivery_landmark TEXT DEFAULT '',
  delivery_lat DOUBLE PRECISION,
  delivery_lng DOUBLE PRECISION,
  delivery_instructions TEXT DEFAULT '',
  payment_method TEXT DEFAULT 'cod',              -- cod | online
  payment_status TEXT DEFAULT 'pending',          -- pending | paid | failed | cod
  status TEXT DEFAULT 'PENDING_STORE_APPROVAL',
  delay_reason TEXT DEFAULT '',
  created_at TIMESTAMPTZ DEFAULT now(),
  updated_at TIMESTAMPTZ DEFAULT now()
);

-- ════════════════════════════════════════════════════════════
-- 3. ORDER ITEMS — price snapshot preserved at order time
-- ════════════════════════════════════════════════════════════

CREATE TABLE IF NOT EXISTS grocery_order_items (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  order_id BIGINT NOT NULL REFERENCES grocery_orders(id) ON DELETE CASCADE,
  product_id BIGINT REFERENCES grocery_products(id) ON DELETE SET NULL,
  product_name TEXT NOT NULL,                     -- snapshot
  product_image TEXT DEFAULT '',                  -- snapshot
  brand TEXT DEFAULT '',                          -- snapshot
  unit TEXT DEFAULT '',                           -- snapshot (pack size)
  price_at_order NUMERIC(10,2) NOT NULL,          -- snapshot
  qty INT NOT NULL DEFAULT 1,
  line_total NUMERIC(10,2) NOT NULL DEFAULT 0,
  availability TEXT DEFAULT 'available',          -- available | unavailable | replacement_proposed | replaced | removed
  replacement_product_id BIGINT,
  replacement_name TEXT DEFAULT '',
  replacement_price NUMERIC(10,2),
  replacement_unit TEXT DEFAULT '',
  replacement_qty INT,
  is_customer_approved BOOLEAN DEFAULT true,
  created_at TIMESTAMPTZ DEFAULT now()
);

-- ════════════════════════════════════════════════════════════
-- 4. ORDER STATUS HISTORY
-- ════════════════════════════════════════════════════════════

CREATE TABLE IF NOT EXISTS grocery_order_status_history (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  order_id BIGINT NOT NULL REFERENCES grocery_orders(id) ON DELETE CASCADE,
  from_status TEXT,
  to_status TEXT NOT NULL,
  changed_by UUID,
  changed_by_role TEXT DEFAULT '',                -- customer | store | admin | system
  note TEXT DEFAULT '',
  created_at TIMESTAMPTZ DEFAULT now()
);

-- ════════════════════════════════════════════════════════════
-- 5. DELIVERY DETAILS (store's own delivery person)
-- ════════════════════════════════════════════════════════════

CREATE TABLE IF NOT EXISTS grocery_delivery_details (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  order_id BIGINT NOT NULL UNIQUE REFERENCES grocery_orders(id) ON DELETE CASCADE,
  delivery_person_name TEXT DEFAULT '',
  delivery_person_phone TEXT DEFAULT '',
  dispatched_at TIMESTAMPTZ,
  delivered_at TIMESTAMPTZ,
  failed_at TIMESTAMPTZ,
  failure_reason TEXT DEFAULT '',
  created_at TIMESTAMPTZ DEFAULT now()
);

-- ════════════════════════════════════════════════════════════
-- 6. SUPPORT REQUESTS
-- ════════════════════════════════════════════════════════════

CREATE TABLE IF NOT EXISTS grocery_support_requests (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  order_id BIGINT NOT NULL REFERENCES grocery_orders(id) ON DELETE CASCADE,
  customer_id UUID REFERENCES auth.users(id),
  issue_type TEXT DEFAULT '',                     -- order_delayed | missing_item | wrong_item | damaged_item | payment_issue | delivery_issue | cancel_request | contact_support
  message TEXT DEFAULT '',
  status TEXT DEFAULT 'open',                     -- open | resolved | closed
  resolution TEXT DEFAULT '',
  created_at TIMESTAMPTZ DEFAULT now(),
  resolved_at TIMESTAMPTZ
);

-- ════════════════════════════════════════════════════════════
-- 7. CONFIGURATION — delivery charges / radius / rules (admin-editable)
-- ════════════════════════════════════════════════════════════

CREATE TABLE IF NOT EXISTS grocery_config (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  key TEXT UNIQUE NOT NULL,
  value TEXT DEFAULT '',
  description TEXT DEFAULT '',
  updated_at TIMESTAMPTZ DEFAULT now()
);

INSERT INTO grocery_config (key, value, description) VALUES
  ('normal_delivery_charge', '50', 'Delivery charge for normal orders (rupees)'),
  ('large_delivery_charge', '150', 'Delivery charge for large / monthly orders (rupees)'),
  ('free_delivery_threshold', '2000', 'Above this subtotal (rupees), delivery charge is ₹100 instead of ₹50'),
  ('service_radius_km', '5', 'Default delivery service radius in km from store'),
  ('normal_expected_hours', '6', 'Expected delivery window hours for normal orders'),
  ('large_expected_hours', '24', 'Expected delivery window hours for large orders')
ON CONFLICT (key) DO NOTHING;

-- ════════════════════════════════════════════════════════════
-- 8. NOTIFICATIONS — extend the existing table for targeting
-- ════════════════════════════════════════════════════════════

ALTER TABLE notifications ADD COLUMN IF NOT EXISTS notification_type TEXT DEFAULT 'general';
ALTER TABLE notifications ADD COLUMN IF NOT EXISTS recipient_user_id UUID;
ALTER TABLE notifications ADD COLUMN IF NOT EXISTS order_id BIGINT;
CREATE INDEX IF NOT EXISTS idx_notifications_recipient ON notifications(recipient_user_id);
CREATE INDEX IF NOT EXISTS idx_notifications_order ON notifications(order_id);

-- ════════════════════════════════════════════════════════════
-- 9. VIEWS
-- ════════════════════════════════════════════════════════════

CREATE OR REPLACE VIEW v_grocery_catalog AS
SELECT
  p.id, p.shop_id AS store_id, p.name, p.image_url, p.price, p.unit, p.description,
  p.brand, p.is_available, p.is_hidden, p.in_stock, p.sort_order, p.created_at, p.updated_at,
  p.category_id, c.name AS category_name, c.sort_order AS category_sort,
  p.subcategory_id, s.name AS subcategory_name
FROM grocery_products p
LEFT JOIN grocery_categories c ON c.id = p.category_id
LEFT JOIN grocery_subcategories s ON s.id = p.subcategory_id
WHERE p.is_hidden = false AND p.is_available = true;

CREATE OR REPLACE VIEW v_grocery_orders AS
SELECT
  o.id, o.order_no, o.customer_id, o.store_id, o.order_type,
  o.customer_name, o.customer_phone,
  o.subtotal, o.delivery_charge, o.total,
  o.delivery_address, o.delivery_landmark, o.delivery_instructions,
  o.payment_method, o.payment_status, o.status, o.delay_reason,
  o.created_at, o.updated_at,
  st.name AS store_name, st.operating_status AS store_operating_status,
  u.user_metadata_name,
  dd.delivery_person_name, dd.delivery_person_phone, dd.dispatched_at, dd.delivered_at
FROM grocery_orders o
JOIN grocery_shops st ON st.id = o.store_id
LEFT JOIN LATERAL (
  SELECT COALESCE(raw_user_meta_data->>'name', '') AS user_metadata_name
  FROM auth.users WHERE id = o.customer_id
) u ON true
LEFT JOIN grocery_delivery_details dd ON dd.order_id = o.id;

CREATE OR REPLACE VIEW v_grocery_order_items AS
SELECT
  i.*, o.store_id, o.customer_id, o.status AS order_status
FROM grocery_order_items i
JOIN grocery_orders o ON o.id = i.order_id;

GRANT SELECT ON v_grocery_catalog, v_grocery_orders, v_grocery_order_items TO anon, authenticated;

-- ════════════════════════════════════════════════════════════
-- 10. RLS
-- ════════════════════════════════════════════════════════════

ALTER TABLE grocery_orders ENABLE ROW LEVEL SECURITY;
ALTER TABLE grocery_order_items ENABLE ROW LEVEL SECURITY;
ALTER TABLE grocery_order_status_history ENABLE ROW LEVEL SECURITY;
ALTER TABLE grocery_delivery_details ENABLE ROW LEVEL SECURITY;
ALTER TABLE grocery_support_requests ENABLE ROW LEVEL SECURITY;
ALTER TABLE grocery_config ENABLE ROW LEVEL SECURITY;

-- grocery_orders: customer sees own; store staff see store orders
DROP POLICY IF EXISTS "Customers read own orders" ON grocery_orders;
CREATE POLICY "Customers read own orders" ON grocery_orders
  FOR SELECT USING (auth.uid() = customer_id);

DROP POLICY IF EXISTS "Staff read store orders" ON grocery_orders;
CREATE POLICY "Staff read store orders" ON grocery_orders
  FOR SELECT USING (
    auth.role() = 'authenticated' AND (
      auth.jwt() ->> 'is_admin' = 'true'
      OR auth.jwt() ->> 'email' = '7398500509@onedistrict.app'
      OR auth.uid() IN (SELECT store_owner_id FROM grocery_shops WHERE id = store_id)
    )
  );

-- grocery_order_items via order
DROP POLICY IF EXISTS "Read order items via order" ON grocery_order_items;
CREATE POLICY "Read order items via order" ON grocery_order_items
  FOR SELECT USING (
    auth.uid() = (SELECT customer_id FROM grocery_orders WHERE id = order_id)
    OR (
      auth.role() = 'authenticated' AND (
        auth.jwt() ->> 'is_admin' = 'true'
        OR auth.jwt() ->> 'email' = '7398500509@onedistrict.app'
        OR auth.uid() = (SELECT st.store_owner_id FROM grocery_orders o JOIN grocery_shops st ON st.id = o.store_id WHERE o.id = order_id)
      )
    )
  );

DROP POLICY IF EXISTS "Read status history via order" ON grocery_order_status_history;
CREATE POLICY "Read status history via order" ON grocery_order_status_history
  FOR SELECT USING (
    auth.uid() = (SELECT customer_id FROM grocery_orders WHERE id = order_id)
    OR (
      auth.role() = 'authenticated' AND (
        auth.jwt() ->> 'is_admin' = 'true'
        OR auth.jwt() ->> 'email' = '7398500509@onedistrict.app'
        OR auth.uid() = (SELECT st.store_owner_id FROM grocery_orders o JOIN grocery_shops st ON st.id = o.store_id WHERE o.id = order_id)
      )
    )
  );

DROP POLICY IF EXISTS "Read delivery details via order" ON grocery_delivery_details;
CREATE POLICY "Read delivery details via order" ON grocery_delivery_details
  FOR SELECT USING (
    auth.uid() = (SELECT customer_id FROM grocery_orders WHERE id = order_id)
    OR (
      auth.role() = 'authenticated' AND (
        auth.jwt() ->> 'is_admin' = 'true'
        OR auth.jwt() ->> 'email' = '7398500509@onedistrict.app'
        OR auth.uid() = (SELECT st.store_owner_id FROM grocery_orders o JOIN grocery_shops st ON st.id = o.store_id WHERE o.id = order_id)
      )
    )
  );

-- Support requests
DROP POLICY IF EXISTS "Customers read own support" ON grocery_support_requests;
CREATE POLICY "Customers read own support" ON grocery_support_requests
  FOR SELECT USING (auth.uid() = customer_id);
DROP POLICY IF EXISTS "Staff read support" ON grocery_support_requests;
CREATE POLICY "Staff read support" ON grocery_support_requests
  FOR SELECT USING (
    auth.role() = 'authenticated' AND (
      auth.jwt() ->> 'is_admin' = 'true'
      OR auth.jwt() ->> 'email' = '7398500509@onedistrict.app'
      OR auth.uid() IN (
        SELECT st.store_owner_id FROM grocery_orders o JOIN grocery_shops st ON st.id = o.store_id WHERE o.id = (SELECT order_id FROM grocery_support_requests sr WHERE sr.id = grocery_support_requests.id)
      )
    )
  );
DROP POLICY IF EXISTS "Staff update support" ON grocery_support_requests;
CREATE POLICY "Staff update support" ON grocery_support_requests
  FOR UPDATE USING (
    auth.role() = 'authenticated' AND (
      auth.jwt() ->> 'is_admin' = 'true'
      OR auth.jwt() ->> 'email' = '7398500509@onedistrict.app'
      OR auth.uid() IN (
        SELECT st.store_owner_id FROM grocery_orders o JOIN grocery_shops st ON st.id = o.store_id WHERE o.id = (SELECT order_id FROM grocery_support_requests sr WHERE sr.id = grocery_support_requests.id)
      )
    )
  );

-- Config: public read, admin write
DROP POLICY IF EXISTS "Anyone reads grocery config" ON grocery_config;
CREATE POLICY "Anyone reads grocery config" ON grocery_config FOR SELECT USING (true);
DROP POLICY IF EXISTS "Admins manage grocery config" ON grocery_config;
CREATE POLICY "Admins manage grocery config" ON grocery_config
  FOR ALL USING (
    auth.role() = 'authenticated' AND (
      auth.jwt() ->> 'is_admin' = 'true'
      OR auth.jwt() ->> 'email' = '7398500509@onedistrict.app'
    )
  );

-- Shops & products: public read; staff (owner/admin) manage
DROP POLICY IF EXISTS "Admins can manage grocery shops" ON grocery_shops;
CREATE POLICY "Admins can manage grocery shops" ON grocery_shops
  FOR ALL USING (
    auth.role() = 'authenticated' AND (
      auth.jwt() ->> 'is_admin' = 'true'
      OR auth.jwt() ->> 'email' = '7398500509@onedistrict.app'
      OR auth.uid() = store_owner_id
    )
  );

DROP POLICY IF EXISTS "Admins can manage grocery products" ON grocery_products;
CREATE POLICY "Admins can manage grocery products" ON grocery_products
  FOR ALL USING (
    auth.role() = 'authenticated' AND (
      auth.jwt() ->> 'is_admin' = 'true'
      OR auth.jwt() ->> 'email' = '7398500509@onedistrict.app'
      OR auth.uid() IN (SELECT store_owner_id FROM grocery_shops WHERE id = shop_id)
    )
  );

-- ════════════════════════════════════════════════════════════
-- 11. HELPERS
-- ════════════════════════════════════════════════════════════

-- Internal: create a notification (bypasses RLS inside SECURITY DEFINER fns)
CREATE OR REPLACE FUNCTION grocery_notify(
  p_type TEXT, p_recipient UUID, p_order_id BIGINT, p_title TEXT, p_body TEXT
) RETURNS VOID LANGUAGE plpgsql AS $$
BEGIN
  IF p_recipient IS NULL THEN RETURN; END IF;
  INSERT INTO notifications (title, body, notification_type, recipient_user_id, order_id)
  VALUES (p_title, p_body, p_type, p_recipient, p_order_id);
END $$;

-- Internal: record a status history row
CREATE OR REPLACE FUNCTION grocery_record_history(
  p_order_id BIGINT, p_from TEXT, p_to TEXT, p_role TEXT, p_note TEXT, p_changed_by UUID
) RETURNS VOID LANGUAGE plpgsql AS $$
BEGIN
  INSERT INTO grocery_order_status_history (order_id, from_status, to_status, changed_by, changed_by_role, note)
  VALUES (p_order_id, p_from, p_to, p_changed_by, p_role, p_note);
END $$;

-- Live customer targets for staff functions (owner + admin id if known)
CREATE OR REPLACE FUNCTION grocery_staff_recipients(p_order_id BIGINT)
RETURNS TABLE (uid UUID) LANGUAGE sql STABLE AS $$
  SELECT store_owner_id FROM grocery_orders o JOIN grocery_shops st ON st.id = o.store_id WHERE o.id = p_order_id
  UNION
  SELECT id FROM auth.users WHERE email = '7398500509@onedistrict.app';
$$;

-- Haversine distance (km)
CREATE OR REPLACE FUNCTION grocery_distance_km(lat1 double precision, lng1 double precision, lat2 double precision, lng2 double precision)
RETURNS double precision LANGUAGE sql IMMUTABLE AS $$
  SELECT 6371.0 * acos(
    LEAST(1.0, GREATEST(-1.0,
      radians(lat1) * radians(lat2) + cos(radians(lat1)) * cos(radians(lat2)) * cos(radians(lng2) - radians(lng1))
    ))
  );
$$;

-- ════════════════════════════════════════════════════════════
-- 12. CUSTOMER: PLACE ORDER  (price snapshot at order time)
-- ════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION grocery_place_order(
  p_store_id BIGINT,
  p_order_type TEXT,           -- 'normal' | 'large'
  p_customer_name TEXT,
  p_customer_phone TEXT,
  p_address TEXT,
  p_landmark TEXT,
  p_lat DOUBLE PRECISION,
  p_lng DOUBLE PRECISION,
  p_instructions TEXT,
  p_payment_method TEXT,       -- 'cod' | 'online'
  p_items JSONB                -- [{"product_id":1,"qty":2}]
) RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER AS $$
DECLARE
  v_order_id BIGINT;
  v_subtotal NUMERIC := 0;
  v_delivery NUMERIC := 0;
  v_total NUMERIC := 0;
  v_item JSONB;
  v_product RECORD;
  v_qty INT;
  v_store RECORD;
  v_radius NUMERIC;
  v_dist DOUBLE PRECISION;
  v_charge_key TEXT;
  v_customer UUID := auth.uid();
  v_free_threshold NUMERIC;
  v_initial_status TEXT;
  v_is_online BOOLEAN;
BEGIN
  IF v_customer IS NULL THEN RAISE EXCEPTION 'LOGIN_REQUIRED'; END IF;
  IF p_store_id IS NULL OR p_items IS NULL OR jsonb_array_length(p_items) = 0 THEN
    RAISE EXCEPTION 'INVALID_ORDER';
  END IF;

  SELECT * INTO v_store FROM grocery_shops WHERE id = p_store_id;
  IF v_store IS NULL THEN RAISE EXCEPTION 'STORE_NOT_FOUND'; END IF;
  IF v_store.operating_status IN ('closed', 'temporarily_unavailable') THEN
    RAISE EXCEPTION 'STORE_CLOSED';
  END IF;
  IF v_store.delivery_available IS FALSE THEN
    RAISE EXCEPTION 'DELIVERY_UNAVAILABLE';
  END IF;

  -- Service area check (only when customer pin + store coords present)
  IF v_store.latitude IS NOT NULL AND v_store.longitude IS NOT NULL AND p_lat IS NOT NULL AND p_lng IS NOT NULL THEN
    SELECT COALESCE((SELECT value::numeric FROM grocery_config WHERE key = 'service_radius_km'), 5) INTO v_radius;
    SELECT grocery_distance_km(v_store.latitude, v_store.longitude, p_lat, p_lng) INTO v_dist;
    IF v_dist > COALESCE(v_radius, 5) THEN
      RAISE EXCEPTION 'OUTSIDE_SERVICE_AREA';
    END IF;
  END IF;

  -- Tiered delivery charge: subtotal below threshold = ₹50, at/above = ₹100 (value-based, order type independent).
  SELECT COALESCE((SELECT value::numeric FROM grocery_config WHERE key = 'normal_delivery_charge'), 50) INTO v_delivery;
  SELECT COALESCE((SELECT value::numeric FROM grocery_config WHERE key = 'free_delivery_threshold'), 2000) INTO v_free_threshold;

  -- Online payments start as AWAITING_PAYMENT (store not notified until paid).
  v_is_online := COALESCE(p_payment_method, 'cod') = 'online';
  v_initial_status := CASE WHEN v_is_online THEN 'AWAITING_PAYMENT' ELSE 'PENDING_STORE_APPROVAL' END;

  BEGIN
    INSERT INTO grocery_orders (
      customer_id, store_id, order_type, customer_name, customer_phone,
      delivery_address, delivery_landmark, delivery_lat, delivery_lng, delivery_instructions,
      payment_method, payment_status, status, delivery_charge
    ) VALUES (
      v_customer, p_store_id, COALESCE(p_order_type, 'normal'),
      COALESCE(NULLIF(p_customer_name, ''), 'Customer'),
      COALESCE(p_customer_phone, ''),
      COALESCE(p_address, ''), COALESCE(p_landmark, ''), p_lat, p_lng, COALESCE(p_instructions, ''),
      COALESCE(p_payment_method, 'cod'), 'pending', v_initial_status, v_delivery
    ) RETURNING id INTO v_order_id;
  EXCEPTION WHEN OTHERS THEN
    RAISE EXCEPTION 'ORDER_CREATE_FAILED';
  END;

  -- Build items with price snapshot + live availability check
  FOR v_item IN SELECT * FROM jsonb_array_elements(p_items) LOOP
    v_qty := (v_item->>'qty')::int;
    IF v_qty IS NULL OR v_qty < 1 THEN CONTINUE; END IF;
    SELECT id, name, image_url, brand, unit, price, is_available, is_hidden
      INTO v_product
      FROM grocery_products WHERE id = (v_item->>'product_id')::bigint AND shop_id = p_store_id;
    IF v_product.id IS NULL THEN CONTINUE; END IF;
    IF v_product.is_available IS NOT TRUE OR v_product.is_hidden IS TRUE THEN
      CONTINUE;  -- never orderable, skip silently and let client handle "no items"
    END IF;
    INSERT INTO grocery_order_items (
      order_id, product_id, product_name, product_image, brand, unit,
      price_at_order, qty, line_total, availability
    ) VALUES (
      v_order_id, v_product.id, v_product.name, v_product.image_url, v_product.brand, v_product.unit,
      v_product.price, v_qty, v_product.price * v_qty, 'available'
    );
    v_subtotal := v_subtotal + v_product.price * v_qty;
  END LOOP;

  IF v_subtotal = 0 THEN
    DELETE FROM grocery_orders WHERE id = v_order_id;
    RAISE EXCEPTION 'NO_ORDERABLE_ITEMS';
  END IF;

  IF v_subtotal >= v_free_threshold THEN v_delivery := 100; ELSE v_delivery := 50; END IF;
  v_total := v_subtotal + v_delivery;

  UPDATE grocery_orders
    SET order_no = 'OD-GROCERY-' || lpad(v_order_id::text, 5, '0'),
        subtotal = v_subtotal, delivery_charge = v_delivery, total = v_total,
        updated_at = now()
    WHERE id = v_order_id;

  PERFORM grocery_record_history(v_order_id, NULL, v_initial_status, 'customer', 'Order placed', v_customer);

  -- Customer always notified (no order-id in text)
  PERFORM grocery_notify('ORDER_RECEIVED', v_customer, v_order_id,
    'Order received',
    CASE WHEN v_is_online
      THEN 'Your order has been received. Please complete the payment to confirm it.'
      ELSE 'Your order has been received and is waiting for store confirmation.'
    END);

  -- Store + admin notified ONLY for COD (online waits for payment confirmation)
  IF NOT v_is_online THEN
    PERFORM grocery_notify('NEW_ORDER', store.store_owner_id, v_order_id,
      'New Grocery Order',
      'A new grocery order has been received from ' || COALESCE(p_customer_name, 'Customer') || '.')
      FROM grocery_shops store WHERE store.id = p_store_id;
    PERFORM grocery_notify('NEW_ORDER', (SELECT id FROM auth.users WHERE email = '7398500509@onedistrict.app'), v_order_id,
      'New Grocery Order',
      'A new grocery order has been received.');
  END IF;

  RETURN jsonb_build_object('order_id', v_order_id, 'order_no', 'OD-GROCERY-' || lpad(v_order_id::text, 5, '0'), 'total', v_total, 'subtotal', v_subtotal, 'delivery_charge', v_delivery);
END $$;

GRANT EXECUTE ON FUNCTION grocery_place_order(BIGINT, TEXT, TEXT, TEXT, TEXT, TEXT, DOUBLE PRECISION, DOUBLE PRECISION, TEXT, TEXT, JSONB) TO authenticated;

-- ════════════════════════════════════════════════════════════
-- 13a. CONFIRM ONLINE PAYMENT — flips AWAITING_PAYMENT →
--      PENDING_STORE_APPROVAL and notifies store + admin.
--      Service-role only (called from grocery-verify edge fn).
-- ════════════════════════════════════════════════════════════
CREATE OR REPLACE FUNCTION grocery_confirm_online_payment(
  p_order_id BIGINT,
  p_payment_id TEXT,
  p_signature TEXT
) RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER AS $$
DECLARE
  v_order RECORD;
  v_store RECORD;
BEGIN
  SELECT * INTO v_order FROM grocery_orders WHERE id = p_order_id;
  IF v_order.id IS NULL THEN RAISE EXCEPTION 'ORDER_NOT_FOUND'; END IF;

  IF v_order.payment_status = 'paid' THEN
    RETURN jsonb_build_object('order_id', p_order_id, 'payment_status', 'paid', 'status', v_order.status);
  END IF;

  UPDATE grocery_orders
    SET payment_status = 'paid',
        gateway_payment_id = COALESCE(p_payment_id, gateway_payment_id),
        gateway_signature = COALESCE(p_signature, gateway_signature),
        updated_at = now()
    WHERE id = p_order_id;

  IF v_order.status = 'AWAITING_PAYMENT' THEN
    UPDATE grocery_orders SET status = 'PENDING_STORE_APPROVAL', updated_at = now() WHERE id = p_order_id;
    PERFORM grocery_record_history(p_order_id, 'AWAITING_PAYMENT', 'PENDING_STORE_APPROVAL', 'system', 'Payment received — order forwarded to store', v_order.customer_id);

    SELECT * INTO v_store FROM grocery_shops WHERE id = v_order.store_id;
    IF v_store.id IS NOT NULL THEN
      PERFORM grocery_notify('NEW_ORDER', v_store.store_owner_id, p_order_id,
        'New Grocery Order', 'A new grocery order has been received.');
    END IF;
    PERFORM grocery_notify('NEW_ORDER', (SELECT id FROM auth.users WHERE email = '7398500509@onedistrict.app'), p_order_id,
      'New Grocery Order', 'A new grocery order has been received.');
  END IF;

  RETURN jsonb_build_object('order_id', p_order_id, 'payment_status', 'paid', 'status', (SELECT status FROM grocery_orders WHERE id = p_order_id));
END $$;

REVOKE EXECUTE ON FUNCTION grocery_confirm_online_payment(BIGINT, TEXT, TEXT) FROM anon, authenticated;

-- ════════════════════════════════════════════════════════════
-- 13b. CUSTOMER: EDIT PENDING ORDER (before store approval)
-- ════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION grocery_customer_edit(
  p_order_id BIGINT,
  p_items JSONB,
  p_address TEXT,
  p_landmark TEXT,
  p_lat DOUBLE PRECISION,
  p_lng DOUBLE PRECISION,
  p_instructions TEXT
) RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER AS $$
DECLARE
  v_order RECORD;
  v_item JSONB;
  v_product RECORD;
  v_qty INT;
  v_subtotal NUMERIC := 0;
  v_customer UUID := auth.uid();
  v_total NUMERIC;
BEGIN
  SELECT * INTO v_order FROM grocery_orders WHERE id = p_order_id AND customer_id = v_customer;
  IF v_order.id IS NULL THEN RAISE EXCEPTION 'ORDER_NOT_FOUND'; END IF;
  IF v_order.status <> 'PENDING_STORE_APPROVAL' THEN
    RAISE EXCEPTION 'ORDER_LOCKED';  -- can only edit before store accepts
  END IF;
  IF p_items IS NULL OR jsonb_array_length(p_items) = 0 THEN RAISE EXCEPTION 'INVALID_ORDER'; END IF;

  DELETE FROM grocery_order_items WHERE order_id = p_order_id;
  FOR v_item IN SELECT * FROM jsonb_array_elements(p_items) LOOP
    v_qty := (v_item->>'qty')::int;
    IF v_qty IS NULL OR v_qty < 1 THEN CONTINUE; END IF;
    SELECT id, name, image_url, brand, unit, price, is_available, is_hidden
      INTO v_product FROM grocery_products WHERE id = (v_item->>'product_id')::bigint AND shop_id = v_order.store_id;
    IF v_product.id IS NULL OR v_product.is_available IS NOT TRUE OR v_product.is_hidden IS TRUE THEN CONTINUE; END IF;
    INSERT INTO grocery_order_items (order_id, product_id, product_name, product_image, brand, unit, price_at_order, qty, line_total, availability)
    VALUES (p_order_id, v_product.id, v_product.name, v_product.image_url, v_product.brand, v_product.unit, v_product.price, v_qty, v_product.price * v_qty, 'available');
    v_subtotal := v_subtotal + v_product.price * v_qty;
  END LOOP;
  IF v_subtotal = 0 THEN RAISE EXCEPTION 'NO_ORDERABLE_ITEMS'; END IF;

  v_total := v_subtotal + v_order.delivery_charge;
  UPDATE grocery_orders
    SET subtotal = v_subtotal, total = v_total,
        delivery_address = COALESCE(p_address, delivery_address),
        delivery_landmark = COALESCE(p_landmark, delivery_landmark),
        delivery_lat = COALESCE(p_lat, delivery_lat),
        delivery_lng = COALESCE(p_lng, delivery_lng),
        delivery_instructions = COALESCE(p_instructions, delivery_instructions),
        updated_at = now()
    WHERE id = p_order_id;

  PERFORM grocery_record_history(p_order_id, 'PENDING_STORE_APPROVAL', 'PENDING_STORE_APPROVAL', 'customer', 'Order edited by customer', v_customer);
  PERFORM grocery_notify('ORDER_UPDATED', (SELECT store_owner_id FROM grocery_shops WHERE id = v_order.store_id), p_order_id,
    'Order updated', 'A customer updated their order.');
  PERFORM grocery_notify('ORDER_UPDATED', (SELECT id FROM auth.users WHERE email = '7398500509@onedistrict.app'), p_order_id,
    'Order updated', 'A customer updated their order.');

  RETURN jsonb_build_object('order_id', p_order_id, 'subtotal', v_subtotal, 'total', v_total);
END $$;

GRANT EXECUTE ON FUNCTION grocery_customer_edit(BIGINT, JSONB, TEXT, TEXT, DOUBLE PRECISION, DOUBLE PRECISION, TEXT) TO authenticated;

-- ════════════════════════════════════════════════════════════
-- 14. CUSTOMER: CANCEL (only before store approves)
-- ════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION grocery_customer_cancel(p_order_id BIGINT) RETURNS BOOLEAN
LANGUAGE plpgsql SECURITY DEFINER AS $$
DECLARE
  v_order RECORD;
  v_store RECORD;
BEGIN
  SELECT * INTO v_order FROM grocery_orders WHERE id = p_order_id AND customer_id = auth.uid();
  IF v_order.id IS NULL THEN RAISE EXCEPTION 'ORDER_NOT_FOUND'; END IF;
  IF v_order.status NOT IN ('AWAITING_PAYMENT', 'PENDING_STORE_APPROVAL', 'WAITING_FOR_CUSTOMER_CONFIRMATION') THEN
    RAISE EXCEPTION 'ORDER_LOCKED';
  END IF;
  UPDATE grocery_orders SET status = 'CUSTOMER_CANCELLED', updated_at = now() WHERE id = p_order_id;
  PERFORM grocery_record_history(p_order_id, v_order.status, 'CUSTOMER_CANCELLED', 'customer', 'Cancelled by customer', auth.uid());
  SELECT * INTO v_store FROM grocery_shops WHERE id = v_order.store_id;
  PERFORM grocery_notify('ORDER_CANCELLED', v_store.store_owner_id, p_order_id, 'Order cancelled', 'A customer order has been cancelled.');
  PERFORM grocery_notify('ORDER_CANCELLED', (SELECT id FROM auth.users WHERE email = '7398500509@onedistrict.app'), p_order_id, 'Order cancelled', 'A customer order has been cancelled.');
  RETURN true;
END $$;

GRANT EXECUTE ON FUNCTION grocery_customer_cancel(BIGINT) TO authenticated;

-- ════════════════════════════════════════════════════════════
-- 15. STAFF: REVIEW ITEM AVAILABILITY (partial availability)
--       p_items: [{"item_id":1,"available":true,"replacement_product_id":null}]
-- ════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION grocery_review_items(p_order_id BIGINT, p_items JSONB)
RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER AS $$
DECLARE
  v_order RECORD;
  v_item JSONB;
  v_oi RECORD;
  v_rep RECORD;
  v_any_unavailable BOOLEAN := false;
  v_available_count INT := 0;
  v_total_count INT := 0;
  v_role TEXT;
  v_customer UUID;
BEGIN
  SELECT * INTO v_order FROM grocery_orders WHERE id = p_order_id;
  IF v_order.id IS NULL THEN RAISE EXCEPTION 'ORDER_NOT_FOUND'; END IF;
  IF NOT EXISTS (
    SELECT 1 FROM grocery_shops
    WHERE id = v_order.store_id AND (
      store_owner_id = auth.uid()
      OR auth.jwt() ->> 'is_admin' = 'true'
      OR auth.jwt() ->> 'email' = '7398500509@onedistrict.app'
    )
  ) THEN RAISE EXCEPTION 'UNAUTHORIZED'; END IF;
  IF v_order.status NOT IN ('STORE_ACCEPTED', 'PREPARING') THEN
    RAISE EXCEPTION 'INVALID_STATUS: %', v_order.status;
  END IF;

  v_customer := v_order.customer_id;
  v_role := CASE WHEN auth.jwt() ->> 'is_admin' = 'true' OR auth.jwt() ->> 'email' = '7398500509@onedistrict.app' THEN 'admin' ELSE 'store' END;

  SELECT count(*) INTO v_total_count FROM grocery_order_items WHERE order_id = p_order_id;

  FOR v_item IN SELECT * FROM jsonb_array_elements(p_items) LOOP
    SELECT * INTO v_oi FROM grocery_order_items WHERE id = (v_item->>'item_id')::bigint AND order_id = p_order_id;
    IF v_oi.id IS NULL THEN CONTINUE; END IF;
    IF (v_item->>'available')::boolean = true OR (v_item->>'available') IS NULL THEN
      UPDATE grocery_order_items
        SET availability = 'available', replacement_product_id = NULL, replacement_name = '', replacement_price = NULL, replacement_unit = '', replacement_qty = NULL, is_customer_approved = true
        WHERE id = v_oi.id;
      v_available_count := v_available_count + 1;
    ELSEIF (v_item->>'replacement_product_id')::bigint IS NOT NULL THEN
      SELECT id, name, unit, price INTO v_rep FROM grocery_products
        WHERE id = (v_item->>'replacement_product_id')::bigint AND shop_id = v_order.store_id AND is_available = true AND is_hidden = false;
      IF v_rep.id IS NOT NULL THEN
        UPDATE grocery_order_items
          SET availability = 'replacement_proposed',
              replacement_product_id = v_rep.id, replacement_name = v_rep.name,
              replacement_price = v_rep.price, replacement_unit = v_rep.unit,
              replacement_qty = v_oi.qty, is_customer_approved = false
          WHERE id = v_oi.id;
      ELSE
        UPDATE grocery_order_items SET availability = 'unavailable', is_customer_approved = false WHERE id = v_oi.id;
      END IF;
      v_any_unavailable := true;
    ELSE
      UPDATE grocery_order_items SET availability = 'unavailable', is_customer_approved = false WHERE id = v_oi.id;
      v_any_unavailable := true;
    END IF;
  END LOOP;

  IF v_any_unavailable THEN
    UPDATE grocery_orders SET status = 'WAITING_FOR_CUSTOMER_CONFIRMATION', updated_at = now() WHERE id = p_order_id;
    PERFORM grocery_record_history(p_order_id, v_order.status, 'WAITING_FOR_CUSTOMER_CONFIRMATION', v_role, 'Order reviewed: some items unavailable', auth.uid());
    PERFORM grocery_notify('ITEM_UNAVAILABLE', v_customer, p_order_id,
      'Order updated - review required',
      'Your order has been reviewed. Some items are unavailable. Please review the updated order.');
    PERFORM grocery_notify('CUSTOMER_CONFIRMATION_REQUIRED', (SELECT store_owner_id FROM grocery_shops WHERE id = v_order.store_id), p_order_id,
      'Waiting for customer confirmation', 'Customer is reviewing the updated order.');
  ELSE
    PERFORM grocery_record_history(p_order_id, v_order.status, v_order.status, v_role, 'Order reviewed: all items available', auth.uid());
    PERFORM grocery_notify('ORDER_UPDATED', v_customer, p_order_id,
      'Order confirmed available', 'All items in your order are available.');
  END IF;

  RETURN jsonb_build_object('order_id', p_order_id, 'status', (SELECT status FROM grocery_orders WHERE id = p_order_id),
    'available_count', v_available_count, 'total_count', v_total_count);
END $$;

GRANT EXECUTE ON FUNCTION grocery_review_items(BIGINT, JSONB) TO authenticated;

-- ════════════════════════════════════════════════════════════
-- 16. CUSTOMER: CONFIRM UPDATED ORDER / CANCEL UPDATED ORDER
-- ════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION grocery_customer_confirm(p_order_id BIGINT, p_accept BOOLEAN)
RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER AS $$
DECLARE
  v_order RECORD;
  v_new_subtotal NUMERIC := 0;
  v_total NUMERIC;
  v_customer UUID := auth.uid();
  v_row RECORD;
BEGIN
  SELECT * INTO v_order FROM grocery_orders WHERE id = p_order_id AND customer_id = v_customer;
  IF v_order.id IS NULL THEN RAISE EXCEPTION 'ORDER_NOT_FOUND'; END IF;
  IF v_order.status <> 'WAITING_FOR_CUSTOMER_CONFIRMATION' THEN
    RAISE EXCEPTION 'INVALID_STATUS: %', v_order.status;
  END IF;

  IF NOT p_accept THEN
    UPDATE grocery_orders SET status = 'CUSTOMER_CANCELLED', updated_at = now() WHERE id = p_order_id;
    PERFORM grocery_record_history(p_order_id, v_order.status, 'CUSTOMER_CANCELLED', 'customer', 'Customer cancelled updated order', v_customer);
    PERFORM grocery_notify('ORDER_CANCELLED', (SELECT store_owner_id FROM grocery_shops WHERE id = v_order.store_id), p_order_id,
      'Order cancelled', 'Customer cancelled the updated order.');
    PERFORM grocery_notify('ORDER_CANCELLED', (SELECT id FROM auth.users WHERE email = '7398500509@onedistrict.app'), p_order_id,
      'Order cancelled', 'Customer cancelled the updated order.');
    RETURN jsonb_build_object('order_id', p_order_id, 'status', 'CUSTOMER_CANCELLED');
  END IF;

  -- Accept: adopt replacements, drop unavailable items from pricing
  FOR v_row IN SELECT * FROM grocery_order_items WHERE order_id = p_order_id LOOP
    IF v_row.availability = 'replacement_proposed' THEN
      UPDATE grocery_order_items
        SET availability = 'replaced', is_customer_approved = true
        WHERE id = v_row.id;
      v_new_subtotal := v_new_subtotal + COALESCE(v_row.replacement_price, 0) * COALESCE(v_row.replacement_qty, v_row.qty);
    ELSIF v_row.availability IN ('available') THEN
      v_new_subtotal := v_new_subtotal + v_row.price_at_order * v_row.qty;
    END IF;
    -- 'unavailable' / 'removed' rows are kept for record but excluded from pricing
  END LOOP;

  v_total := v_new_subtotal + v_order.delivery_charge;
  UPDATE grocery_orders SET status = 'STORE_ACCEPTED', subtotal = v_new_subtotal, total = v_total, updated_at = now()
    WHERE id = p_order_id;

  PERFORM grocery_record_history(p_order_id, v_order.status, 'STORE_ACCEPTED', 'customer', 'Customer confirmed updated order', v_customer);
  PERFORM grocery_notify('ORDER_ACCEPTED', (SELECT store_owner_id FROM grocery_shops WHERE id = v_order.store_id), p_order_id,
    'Order confirmed', 'Customer confirmed the updated order. You can start preparing.');
  PERFORM grocery_notify('ORDER_ACCEPTED', (SELECT id FROM auth.users WHERE email = '7398500509@onedistrict.app'), p_order_id,
    'Order confirmed', 'Customer confirmed the updated order.');
  PERFORM grocery_notify('ORDER_UPDATED', v_customer, p_order_id,
    'Order confirmed', 'Your updated order has been confirmed. Total: ' || v_total || ' rupees.');

  RETURN jsonb_build_object('order_id', p_order_id, 'status', 'STORE_ACCEPTED', 'subtotal', v_new_subtotal, 'total', v_total);
END $$;

GRANT EXECUTE ON FUNCTION grocery_customer_confirm(BIGINT, BOOLEAN) TO authenticated;

-- ════════════════════════════════════════════════════════════
-- 17. STAFF: ADVANCE ORDER STATUS (state machine enforced)
--   actions: accept | reject | start_preparing | mark_packed |
--            out_for_delivery | delivered | delivery_failed | add_delay
-- ════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION grocery_advance_status(
  p_order_id BIGINT,
  p_action TEXT,
  p_note TEXT DEFAULT '',
  p_delivery_name TEXT DEFAULT '',
  p_delivery_phone TEXT DEFAULT ''
) RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER AS $$
DECLARE
  v_order RECORD;
  v_from TEXT;
  v_to TEXT;
  v_role TEXT;
  v_note TEXT := COALESCE(p_note, '');
  v_customer UUID;
  v_store RECORD;
BEGIN
  SELECT * INTO v_order FROM grocery_orders WHERE id = p_order_id;
  IF v_order.id IS NULL THEN RAISE EXCEPTION 'ORDER_NOT_FOUND'; END IF;
  SELECT * INTO v_store FROM grocery_shops WHERE id = v_order.store_id;
  IF NOT (
    v_store.store_owner_id = auth.uid()
    OR auth.jwt() ->> 'is_admin' = 'true'
    OR auth.jwt() ->> 'email' = '7398500509@onedistrict.app'
  ) THEN RAISE EXCEPTION 'UNAUTHORIZED'; END IF;

  v_role := CASE WHEN auth.jwt() ->> 'is_admin' = 'true' OR auth.jwt() ->> 'email' = '7398500509@onedistrict.app' THEN 'admin' ELSE 'store' END;
  v_customer := v_order.customer_id;
  v_from := v_order.status;

  -- State machine
  CASE p_action
    WHEN 'accept' THEN
      IF v_from <> 'PENDING_STORE_APPROVAL' THEN RAISE EXCEPTION 'INVALID_TRANSITION'; END IF;
      v_to := 'STORE_ACCEPTED';
      PERFORM grocery_record_history(p_order_id, v_from, v_to, v_role, CASE WHEN v_note = '' THEN 'Order accepted by store' ELSE v_note END, auth.uid());
      PERFORM grocery_notify('ORDER_ACCEPTED', v_customer, p_order_id, 'Order accepted', 'Your order has been accepted by the store.');
    WHEN 'reject' THEN
      IF v_from <> 'PENDING_STORE_APPROVAL' THEN RAISE EXCEPTION 'INVALID_TRANSITION'; END IF;
      v_to := 'STORE_REJECTED';
      PERFORM grocery_record_history(p_order_id, v_from, v_to, v_role, CASE WHEN v_note = '' THEN 'Order rejected by store' ELSE v_note END, auth.uid());
      PERFORM grocery_notify('ORDER_REJECTED', v_customer, p_order_id, 'Order rejected', 'Your order was rejected by the store.');
    WHEN 'start_preparing' THEN
      IF v_from <> 'STORE_ACCEPTED' THEN RAISE EXCEPTION 'INVALID_TRANSITION'; END IF;
      v_to := 'PREPARING';
      PERFORM grocery_record_history(p_order_id, v_from, v_to, v_role, CASE WHEN v_note = '' THEN 'Preparation started' ELSE v_note END, auth.uid());
      PERFORM grocery_notify('ORDER_PREPARING', v_customer, p_order_id, 'Preparing', 'Your order is being prepared.');
    WHEN 'mark_packed' THEN
      IF v_from <> 'PREPARING' THEN RAISE EXCEPTION 'INVALID_TRANSITION'; END IF;
      v_to := 'PACKED';
      PERFORM grocery_record_history(p_order_id, v_from, v_to, v_role, CASE WHEN v_note = '' THEN 'Order packed' ELSE v_note END, auth.uid());
      PERFORM grocery_notify('ORDER_PACKED', v_customer, p_order_id, 'Order packed', 'Your order has been packed.');
    WHEN 'out_for_delivery' THEN
      IF v_from <> 'PACKED' THEN RAISE EXCEPTION 'INVALID_TRANSITION'; END IF;
      v_to := 'OUT_FOR_DELIVERY';
      INSERT INTO grocery_delivery_details (order_id, delivery_person_name, delivery_person_phone, dispatched_at)
      VALUES (p_order_id, COALESCE(p_delivery_name, ''), COALESCE(p_delivery_phone, ''), now())
      ON CONFLICT (order_id) DO UPDATE SET
        delivery_person_name = EXCLUDED.delivery_person_name,
        delivery_person_phone = EXCLUDED.delivery_person_phone,
        dispatched_at = now(), failed_at = NULL, failure_reason = '', delivered_at = NULL;
      PERFORM grocery_record_history(p_order_id, v_from, v_to, v_role, CASE WHEN v_note = '' THEN 'Order out for delivery' ELSE v_note END, auth.uid());
      PERFORM grocery_notify('ORDER_OUT_FOR_DELIVERY', v_customer, p_order_id, 'Out for delivery', 'Your order is out for delivery.');
    WHEN 'delivered' THEN
      IF v_from <> 'OUT_FOR_DELIVERY' THEN RAISE EXCEPTION 'INVALID_TRANSITION'; END IF;
      v_to := 'DELIVERED';
      INSERT INTO grocery_delivery_details (order_id, delivered_at)
      VALUES (p_order_id, now())
      ON CONFLICT (order_id) DO UPDATE SET delivered_at = now();
      PERFORM grocery_record_history(p_order_id, v_from, v_to, v_role, CASE WHEN v_note = '' THEN 'Order delivered' ELSE v_note END, auth.uid());
      PERFORM grocery_notify('ORDER_DELIVERED', v_customer, p_order_id, 'Delivered', 'Your order has been delivered.');
    WHEN 'delivery_failed' THEN
      IF v_from NOT IN ('OUT_FOR_DELIVERY', 'PACKED') THEN RAISE EXCEPTION 'INVALID_TRANSITION'; END IF;
      v_to := 'DELIVERY_FAILED';
      INSERT INTO grocery_delivery_details (order_id, failed_at, failure_reason)
      VALUES (p_order_id, now(), v_note)
      ON CONFLICT (order_id) DO UPDATE SET failed_at = now(), failure_reason = v_note;
      PERFORM grocery_record_history(p_order_id, v_from, v_to, v_role, CASE WHEN v_note = '' THEN 'Delivery failed' ELSE v_note END, auth.uid());
      PERFORM grocery_notify('DELIVERY_FAILED', v_customer, p_order_id, 'Delivery failed', 'Your order could not be delivered.');
    WHEN 'add_delay' THEN
      v_to := v_from;
      UPDATE grocery_orders SET delay_reason = v_note, updated_at = now() WHERE id = p_order_id;
      PERFORM grocery_record_history(p_order_id, v_from, v_from, v_role, CASE WHEN v_note = '' THEN 'Order delayed' ELSE v_note END, auth.uid());
      PERFORM grocery_notify('ORDER_DELAYED', v_customer, p_order_id, 'Order delayed', 'Your order has been delayed. ' || v_note);
      PERFORM grocery_notify('ORDER_DELAYED', (SELECT id FROM auth.users WHERE email = '7398500509@onedistrict.app'), p_order_id,
        'Order delayed', 'A grocery order has been delayed. ' || v_note);
    ELSE
      RAISE EXCEPTION 'UNKNOWN_ACTION';
  END CASE;

  IF v_to <> v_from THEN
    UPDATE grocery_orders SET status = v_to, updated_at = now() WHERE id = p_order_id;
  END IF;

  -- Admin see-through for every major change
  IF p_action IN ('accept','reject','delivered','delivery_failed') THEN
    PERFORM grocery_notify(
      CASE p_action WHEN 'delivered' THEN 'ORDER_DELIVERED' WHEN 'delivery_failed' THEN 'DELIVERY_FAILED'
                    WHEN 'accept' THEN 'ORDER_ACCEPTED' ELSE 'ORDER_REJECTED' END,
      (SELECT id FROM auth.users WHERE email = '7398500509@onedistrict.app'), p_order_id,
      'Order ' || replace(v_to, '_', ' '), 'Order is now ' || replace(v_to, '_', ' ') || '.');
  END IF;

  RETURN jsonb_build_object('order_id', p_order_id, 'from', v_from, 'to', v_to);
END $$;

GRANT EXECUTE ON FUNCTION grocery_advance_status(BIGINT, TEXT, TEXT, TEXT, TEXT) TO authenticated;

-- ════════════════════════════════════════════════════════════
-- 18. CUSTOMER SUPPORT REQUEST
-- ════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION grocery_support_request(p_order_id BIGINT, p_issue_type TEXT, p_message TEXT)
RETURNS BIGINT LANGUAGE plpgsql SECURITY DEFINER AS $$
DECLARE
  v_req_id BIGINT;
  v_order RECORD;
BEGIN
  SELECT * INTO v_order FROM grocery_orders WHERE id = p_order_id;
  IF v_order.id IS NULL THEN RAISE EXCEPTION 'ORDER_NOT_FOUND'; END IF;
  INSERT INTO grocery_support_requests (order_id, customer_id, issue_type, message)
  VALUES (p_order_id, auth.uid(), COALESCE(NULLIF(p_issue_type, ''), 'contact_support'), COALESCE(p_message, ''))
  RETURNING id INTO v_req_id;
  PERFORM grocery_notify('SUPPORT_REQUESTED', (SELECT store_owner_id FROM grocery_shops WHERE id = v_order.store_id), p_order_id,
    'Support requested', 'A customer needs help. Issue: ' || COALESCE(p_issue_type, 'General'));
  PERFORM grocery_notify('SUPPORT_REQUESTED', (SELECT id FROM auth.users WHERE email = '7398500509@onedistrict.app'), p_order_id,
    'Support requested', 'A customer needs help. Issue: ' || COALESCE(p_issue_type, 'General'));
  RETURN v_req_id;
END $$;

GRANT EXECUTE ON FUNCTION grocery_support_request(BIGINT, TEXT, TEXT) TO authenticated;

-- ════════════════════════════════════════════════════════════
-- 19. SEED: default category + assign existing products
-- ════════════════════════════════════════════════════════════

DO $$
DECLARE
  v_store_id BIGINT;
  v_cat_id BIGINT;
  v_sub_id BIGINT;
BEGIN
  SELECT id INTO v_store_id FROM grocery_shops ORDER BY id LIMIT 1;
  IF v_store_id IS NULL THEN RETURN; END IF;
  SELECT id INTO v_cat_id FROM grocery_categories WHERE store_id = v_store_id AND name = 'Essentials' LIMIT 1;
  IF v_cat_id IS NULL THEN
    INSERT INTO grocery_categories (store_id, name, sort_order) VALUES (v_store_id, 'Essentials', 1) RETURNING id INTO v_cat_id;
  END IF;
  SELECT id INTO v_sub_id FROM grocery_subcategories WHERE category_id = v_cat_id AND name = 'Daily Essentials' LIMIT 1;
  IF v_sub_id IS NULL THEN
    INSERT INTO grocery_subcategories (category_id, name, sort_order) VALUES (v_cat_id, 'Daily Essentials', 1) RETURNING id INTO v_sub_id;
  END IF;
  UPDATE grocery_products SET category_id = COALESCE(category_id, v_cat_id), subcategory_id = COALESCE(subcategory_id, v_sub_id) WHERE shop_id = v_store_id;
END $$;

-- ════════════════════════════════════════════════════════════
-- 20. REALTIME for in-app notification snackbar + order updates
-- ════════════════════════════════════════════════════════════

ALTER PUBLICATION supabase_realtime ADD TABLE grocery_orders;
ALTER PUBLICATION supabase_realtime ADD TABLE grocery_order_items;
ALTER PUBLICATION supabase_realtime ADD TABLE grocery_support_requests;