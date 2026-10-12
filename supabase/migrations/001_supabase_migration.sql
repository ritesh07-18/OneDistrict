-- Run this entire file in your Supabase SQL Editor (Dashboard > SQL Editor)

-- 1. BANNERS TABLE
CREATE TABLE IF NOT EXISTS banners (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  image_url TEXT NOT NULL,
  title TEXT DEFAULT '',
  link_url TEXT DEFAULT '',
  sort_order INT DEFAULT 0,
  active BOOLEAN DEFAULT true,
  created_at TIMESTAMPTZ DEFAULT now()
);

ALTER TABLE banners ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Public can view active banners" ON banners
  FOR SELECT USING (active = true);

CREATE POLICY "Admins can manage banners" ON banners
  FOR ALL USING (
    auth.role() = 'authenticated' AND auth.jwt() ->> 'is_admin' = 'true'
  );

-- 2. LISTING REVIEWS TABLE
CREATE TABLE IF NOT EXISTS listing_reviews (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  listing_id BIGINT REFERENCES listings(id) ON DELETE CASCADE,
  user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
  user_email TEXT DEFAULT '',
  rating INT CHECK (rating >= 1 AND rating <= 5),
  comment TEXT DEFAULT '',
  created_at TIMESTAMPTZ DEFAULT now()
);

ALTER TABLE listing_reviews ENABLE ROW LEVEL SECURITY;

-- Add the user_email column to an existing table (safe to run even if created above)
ALTER TABLE listing_reviews ADD COLUMN IF NOT EXISTS user_email TEXT DEFAULT '';

CREATE POLICY "Anyone can read reviews" ON listing_reviews
  FOR SELECT USING (true);

CREATE POLICY "Authenticated users can insert reviews" ON listing_reviews
  FOR INSERT WITH CHECK (auth.role() = 'authenticated');

CREATE POLICY "Admins can delete reviews" ON listing_reviews
  FOR DELETE USING (
    auth.role() = 'authenticated' AND auth.jwt() ->> 'is_admin' = 'true'
  );

-- 3. NOTIFICATIONS TABLE (for admin to send)
CREATE TABLE IF NOT EXISTS notifications (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  title TEXT NOT NULL,
  body TEXT DEFAULT '',
  image_url TEXT DEFAULT '',
  sent_by UUID REFERENCES auth.users(id),
  created_at TIMESTAMPTZ DEFAULT now()
);

ALTER TABLE notifications ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Anyone can read notifications" ON notifications
  FOR SELECT USING (true);

CREATE POLICY "Admins can insert notifications" ON notifications
  FOR INSERT WITH CHECK (
    auth.role() = 'authenticated' AND auth.jwt() ->> 'is_admin' = 'true'
  );

-- 3b. DEVICE TOKENS TABLE (FCM push notification targets)
-- The app upserts one row per Firebase token, keyed to the logged-in user.
CREATE TABLE IF NOT EXISTS device_tokens (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  token TEXT NOT NULL UNIQUE,
  platform TEXT NOT NULL DEFAULT 'android',
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

ALTER TABLE device_tokens ENABLE ROW LEVEL SECURITY;

-- Each user can only manage their own device tokens.
CREATE POLICY "Users can manage their own tokens" ON device_tokens
  FOR ALL USING (auth.uid() = user_id)
  WITH CHECK (auth.uid() = user_id);

-- The sender (edge function runs as service role) needs to read all tokens.
CREATE POLICY "Service role can read tokens" ON device_tokens
  FOR SELECT USING (auth.role() = 'service_role');

-- 4. USER SESSIONS TABLE (for analytics)
CREATE TABLE IF NOT EXISTS user_sessions (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
  session_start TIMESTAMPTZ DEFAULT now(),
  session_end TIMESTAMPTZ
);

ALTER TABLE user_sessions ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Users can insert own sessions" ON user_sessions
  FOR INSERT WITH CHECK (auth.uid() = user_id);

CREATE POLICY "Admins can read sessions" ON user_sessions
  FOR SELECT USING (
    auth.role() = 'authenticated' AND auth.jwt() ->> 'is_admin' = 'true'
  );

-- 5. USER PROFILES TABLE (tracks signup date for analytics)
CREATE TABLE IF NOT EXISTS user_profiles (
  id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  email TEXT,
  created_at TIMESTAMPTZ DEFAULT now()
);

ALTER TABLE user_profiles ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Admins can read profiles" ON user_profiles
  FOR SELECT USING (
    auth.role() = 'authenticated' AND auth.jwt() ->> 'is_admin' = 'true'
  );

-- Auto-create profile on signup
CREATE OR REPLACE FUNCTION handle_new_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER SET search_path = ''
AS $$
BEGIN
  INSERT INTO public.user_profiles (id, email)
  VALUES (NEW.id, NEW.email);
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION handle_new_user();

-- 6. ENABLE REALTIME for notifications (needed for in-app push)
-- Run this separately if the above fails:
-- ALTER PUBLICATION supabase_realtime ADD TABLE notifications;

-- 7. INCREMENT VIEWS FUNCTION (for the view counter)
CREATE OR REPLACE FUNCTION increment_views(listing_id BIGINT)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
BEGIN
  UPDATE listings SET views = COALESCE(views, 0) + 1 WHERE id = listing_id;
END;
$$;

-- 9. FIX ADMIN RLS POLICIES
-- The app treats the user signed in with '7398500509@onedistrict.app' (or a user
-- whose JWT has an 'is_admin' claim) as the admin. These policies match that.
-- IMPORTANT: if your admin login email is different, replace the email below
-- before running.
-- If you prefer, you can instead set "is_admin": true in the admin user's
-- app_metadata in Supabase Dashboard (Authentication > Users > edit user),
-- then the is_admin claim check alone will work.

DROP POLICY IF EXISTS "Admins can manage banners" ON banners;
CREATE POLICY "Admins can manage banners" ON banners
  FOR ALL USING (
    auth.role() = 'authenticated'
    AND (
      auth.jwt() ->> 'is_admin' = 'true'
      OR auth.jwt() ->> 'email' = '7398500509@onedistrict.app'
    )
  );

DROP POLICY IF EXISTS "Admins can insert notifications" ON notifications;
CREATE POLICY "Admins can insert notifications" ON notifications
  FOR INSERT WITH CHECK (
    auth.role() = 'authenticated'
    AND (
      auth.jwt() ->> 'is_admin' = 'true'
      OR auth.jwt() ->> 'email' = '7398500509@onedistrict.app'
    )
  );

DROP POLICY IF EXISTS "Admins can read sessions" ON user_sessions;
CREATE POLICY "Admins can read sessions" ON user_sessions
  FOR SELECT USING (
    auth.role() = 'authenticated'
    AND (
      auth.jwt() ->> 'is_admin' = 'true'
      OR auth.jwt() ->> 'email' = '7398500509@onedistrict.app'
    )
  );

DROP POLICY IF EXISTS "Admins can read profiles" ON user_profiles;
CREATE POLICY "Admins can read profiles" ON user_profiles
  FOR SELECT USING (
    auth.role() = 'authenticated'
    AND (
      auth.jwt() ->> 'is_admin' = 'true'
      OR auth.jwt() ->> 'email' = '7398500509@onedistrict.app'
    )
  );

DROP POLICY IF EXISTS "Admins can delete reviews" ON listing_reviews;
CREATE POLICY "Admins can delete reviews" ON listing_reviews
  FOR DELETE USING (
    auth.role() = 'authenticated'
    AND (
      auth.jwt() ->> 'is_admin' = 'true'
      OR auth.jwt() ->> 'email' = '7398500509@onedistrict.app'
    )
  );

-- 8. GET USER STATS FUNCTION (for analytics)
CREATE OR REPLACE FUNCTION get_user_stats()
RETURNS json
LANGUAGE plpgsql
SECURITY DEFINER SET search_path = ''
AS $$
DECLARE
  total_users int;
  new_last_week int;
BEGIN
  SELECT count(*) INTO total_users FROM auth.users;
  SELECT count(*) INTO new_last_week FROM auth.users
    WHERE created_at > now() - interval '7 days';
  RETURN json_build_object('total', total_users, 'new_last_week', new_last_week);
END;
$$;

-- 10. LISTING CATEGORIES (for category-based browsing)
ALTER TABLE listings ADD COLUMN IF NOT EXISTS category TEXT DEFAULT '';

-- Backfill generic categories from the existing 'type' (only when category is empty)
UPDATE listings SET category = 'Properties' WHERE type = 'Property' AND (category IS NULL OR category = '');
UPDATE listings SET category = 'Vehicles'   WHERE type = 'Vehicle'  AND (category IS NULL OR category = '');
UPDATE listings SET category = 'Business'   WHERE type = 'Business' AND (category IS NULL OR category = '');

-- Backfill professions from title keywords (Service listings with no category yet)
-- Titles look like "shyam-plumber", so a simple LIKE on the keyword catches them.
UPDATE listings SET category = 'Electrician'   WHERE type = 'Service' AND (category IS NULL OR category = '') AND (LOWER(title) LIKE '%electrician%' OR LOWER(title) LIKE '%electric%' OR LOWER(title) LIKE '%wireman%' OR LOWER(title) LIKE '%bijli%');
UPDATE listings SET category = 'Plumber'       WHERE type = 'Service' AND (category IS NULL OR category = '') AND (LOWER(title) LIKE '%plumber%' OR LOWER(title) LIKE '%plumbing%' OR LOWER(title) LIKE '%nalka%');
UPDATE listings SET category = 'Carpenter'     WHERE type = 'Service' AND (category IS NULL OR category = '') AND (LOWER(title) LIKE '%carpenter%' OR LOWER(title) LIKE '%badhai%' OR LOWER(title) LIKE '%furniture%');
UPDATE listings SET category = 'Driver'        WHERE type = 'Service' AND (category IS NULL OR category = '') AND (LOWER(title) LIKE '%driver%');
UPDATE listings SET category = 'POP Worker'    WHERE type = 'Service' AND (category IS NULL OR category = '') AND (LOWER(title) LIKE '%pop worker%' OR LOWER(title) LIKE '%popworker%' OR LOWER(title) LIKE '%pop contractor%' OR LOWER(title) LIKE '%pop design%' OR LOWER(title) LIKE '%pop ceiling%');
UPDATE listings SET category = 'Metal Worker'  WHERE type = 'Service' AND (category IS NULL OR category = '') AND (LOWER(title) LIKE '%metal%' OR LOWER(title) LIKE '%loha%' OR LOWER(title) LIKE '%iron%' OR LOWER(title) LIKE '%fabrication%');
UPDATE listings SET category = 'Painter'       WHERE type = 'Service' AND (category IS NULL OR category = '') AND (LOWER(title) LIKE '%painter%' OR LOWER(title) LIKE '%painting%' OR LOWER(title) LIKE '%paint%' OR LOWER(title) LIKE '%rangi%');
UPDATE listings SET category = 'Mason'         WHERE type = 'Service' AND (category IS NULL OR category = '') AND (LOWER(title) LIKE '%mason%' OR LOWER(title) LIKE '%mistri%');
UPDATE listings SET category = 'Welder'        WHERE type = 'Service' AND (category IS NULL OR category = '') AND (LOWER(title) LIKE '%welder%' OR LOWER(title) LIKE '%welding%');
UPDATE listings SET category = 'AC Repair'     WHERE type = 'Service' AND (category IS NULL OR category = '') AND (LOWER(title) LIKE '%ac repair%' OR LOWER(title) LIKE '%a/c repair%' OR LOWER(title) LIKE '%ac %' OR LOWER(title) LIKE '%air conditioner%' OR LOWER(title) LIKE '%cooler%');
UPDATE listings SET category = 'Mobile Repair' WHERE type = 'Service' AND (category IS NULL OR category = '') AND (LOWER(title) LIKE '%mobile%' OR LOWER(title) LIKE '%phone repair%');
UPDATE listings SET category = 'Tailor'        WHERE type = 'Service' AND (category IS NULL OR category = '') AND (LOWER(title) LIKE '%tailor%' OR LOWER(title) LIKE '%darzi%' OR LOWER(title) LIKE '%stitching%');
UPDATE listings SET category = 'Mechanic'      WHERE type = 'Service' AND (category IS NULL OR category = '') AND (LOWER(title) LIKE '%mechanic%' OR LOWER(title) LIKE '%workshop%' OR LOWER(title) LIKE '%servicing%');
UPDATE listings SET category = 'Beautician'    WHERE type = 'Service' AND (category IS NULL OR category = '') AND (LOWER(title) LIKE '%beautician%' OR LOWER(title) LIKE '%salon%' OR LOWER(title) LIKE '%parlour%' OR LOWER(title) LIKE '%parlor%' OR LOWER(title) LIKE '%makeup%');
UPDATE listings SET category = 'Cook'          WHERE type = 'Service' AND (category IS NULL OR category = '') AND (LOWER(title) LIKE '%cook%' OR LOWER(title) LIKE '%khansama%' OR LOWER(title) LIKE '%chef%');
UPDATE listings SET category = 'Tutor'         WHERE type = 'Service' AND (category IS NULL OR category = '') AND (LOWER(title) LIKE '%tutor%' OR LOWER(title) LIKE '%tuition%' OR LOWER(title) LIKE '%teacher%' OR LOWER(title) LIKE '%coaching%');
UPDATE listings SET category = 'Photographer'  WHERE type = 'Service' AND (category IS NULL OR category = '') AND (LOWER(title) LIKE '%photographer%' OR LOWER(title) LIKE '%photo%' OR LOWER(title) LIKE '%videographer%');

-- Anything left in Service without a category goes to the generic Services bucket
UPDATE listings SET category = 'Services' WHERE type = 'Service' AND (category IS NULL OR category = '');

-- 11. RECATEGORIZE GENERIC BUCKETS BY TITLE KEYWORD (safe to re-run)
-- Moves listings that are still sitting in the generic Services/Business buckets
-- (or have no category) into the specific category matching their title keyword.
-- Useful after adding new categories like Restaurant, Decoration, Event Planner, Lawn.
DO $$
DECLARE
  r RECORD;
BEGIN
  FOR r IN
    SELECT id, LOWER(title) AS t
    FROM listings
    WHERE category IS NULL OR category = '' OR category IN ('Services', 'Business')
  LOOP
    UPDATE listings SET category =
      CASE
        WHEN r.t LIKE '%restaurant%' OR r.t LIKE '%resturant%' OR r.t LIKE '%dhaba%' THEN 'Restaurant'
        WHEN r.t LIKE '%sweet shop%' OR r.t LIKE '%mithai%' OR r.t LIKE '%sweet shop%' THEN 'Sweet Shop'
        WHEN r.t LIKE '%bakery%' OR r.t LIKE '%baker%' THEN 'Bakery'
        WHEN r.t LIKE '%catering%' OR r.t LIKE '%caterer%' THEN 'Catering'
        WHEN r.t LIKE '%makeup%' OR r.t LIKE '%make-up%' OR r.t LIKE '%bridal%' THEN 'Makeup'
        WHEN r.t LIKE '%firework%' OR r.t LIKE '%cracker%' OR r.t LIKE '%patakha%' THEN 'Fireworks'
        WHEN r.t LIKE '%pandit%' OR r.t LIKE '%purohit%' OR r.t LIKE '%pooja%' OR r.t LIKE '%puja%' OR r.t LIKE '%priest%' THEN 'Pandit Ji'
        WHEN r.t LIKE '%decoration%' OR r.t LIKE '%decorator%' OR r.t LIKE '%decor%' THEN 'Decoration'
        WHEN r.t LIKE '%event planner%' OR r.t LIKE '%event%' OR r.t LIKE '%function%' THEN 'Event Planner'
        WHEN r.t LIKE '%tent house%' OR r.t LIKE '%tent%' OR r.t LIKE '%shamiyana%' THEN 'Tent House'
        WHEN r.t LIKE '%lawn%' OR r.t LIKE '%garden%' OR r.t LIKE '%banquet%' THEN 'Banquet Hall'
        WHEN r.t LIKE '%dj%' OR r.t LIKE '%sound%' THEN 'DJ & Sound'
        WHEN r.t LIKE '%travels%' OR r.t LIKE '%travel%' OR r.t LIKE '%taxi%' OR r.t LIKE '%cab%' THEN 'Travels & Taxi'
        WHEN r.t LIKE '%medical%' OR r.t LIKE '%pharmacy%' OR r.t LIKE '%medicine%' OR r.t LIKE '%pathology%' OR r.t LIKE '%clinic%' THEN 'Pharmacy & Medical'
        WHEN r.t LIKE '%hardware%' THEN 'Hardware Shop'
        WHEN r.t LIKE '%grocery%' OR r.t LIKE '%kirana%' OR r.t LIKE '%provision%' THEN 'Grocery & Kirana'
        WHEN r.t LIKE '%clothing%' OR r.t LIKE '%garment%' OR r.t LIKE '%fashion%' THEN 'Clothing & Fashion'
        WHEN r.t LIKE '%hotel%' OR r.t LIKE '%lodge%' OR r.t LIKE '%guest house%' THEN 'Hotel & Lodge'
        WHEN r.t LIKE '%electronics%' OR r.t LIKE '%tv shop%' THEN 'Electronics Shop'
        WHEN r.t LIKE '%gym%' OR r.t LIKE '%fitness%' THEN 'Gym & Fitness'
        WHEN r.t LIKE '%electrician%' OR r.t LIKE '%electric%' OR r.t LIKE '%wireman%' OR r.t LIKE '%bijli%' THEN 'Electrician'
        WHEN r.t LIKE '%plumber%' OR r.t LIKE '%plumbing%' OR r.t LIKE '%nalka%' THEN 'Plumber'
        WHEN r.t LIKE '%carpenter%' OR r.t LIKE '%badhai%' OR r.t LIKE '%furniture%' THEN 'Carpenter'
        WHEN r.t LIKE '%driver%' THEN 'Driver'
        WHEN r.t LIKE '%pop worker%' OR r.t LIKE '%popworker%' OR r.t LIKE '%pop work%' OR r.t LIKE '%gypsum%' OR r.t LIKE '%pop ceiling%' OR r.t LIKE '%false ceiling%' OR r.t LIKE '%pvc%' THEN 'POP Worker'
        WHEN r.t LIKE '%metal%' OR r.t LIKE '%loha%' OR r.t LIKE '%fabrication%' OR r.t LIKE '%aluminium%' OR r.t LIKE '%aluminum%' OR r.t LIKE '%steel%' OR r.t LIKE '%railing%' THEN 'Metal Worker'
        WHEN r.t LIKE '%painter%' OR r.t LIKE '%painting%' OR r.t LIKE '%paint%' THEN 'Painter'
        WHEN r.t LIKE '%mason%' OR r.t LIKE '%mistri%' THEN 'Mason'
        WHEN r.t LIKE '%welder%' OR r.t LIKE '%welding%' THEN 'Welder'
        WHEN r.t LIKE '%ac repair%' OR r.t LIKE '%a/c repair%' OR r.t LIKE '%air conditioner%' OR r.t LIKE '%cooler%' OR r.t LIKE '%ac & ro%' THEN 'AC Repair'
        WHEN r.t LIKE '%mobile repair%' OR r.t LIKE '%phone repair%' OR r.t LIKE '%mobile%' THEN 'Mobile Repair'
        WHEN r.t LIKE '%tailor%' OR r.t LIKE '%darzi%' OR r.t LIKE '%stitching%' THEN 'Tailor'
        WHEN r.t LIKE '%mechanic%' OR r.t LIKE '%workshop%' OR r.t LIKE '%servicing%' OR r.t LIKE '%bike repair%' OR r.t LIKE '%car repair%' OR r.t LIKE '%car repairing%' OR r.t LIKE '%vehicle repair%' OR r.t LIKE '%auto repair%' OR r.t LIKE '%auto garage%' OR r.t LIKE '%garage%' OR r.t LIKE '%motorcycle repair%' OR r.t LIKE '%scooter repair%' THEN 'Mechanic'
        WHEN r.t LIKE '%daily worker%' OR r.t LIKE '%daily labour%' OR r.t LIKE '%daily labor%' OR r.t LIKE '%mazdoor%' THEN 'Daily Worker'
        WHEN r.t LIKE '%cctv%' OR r.t LIKE '%security service%' THEN 'CCTV & Security'
        WHEN r.t LIKE '%ro filter%' OR r.t LIKE '%r.o%' OR r.t LIKE '%ro service%' OR r.t LIKE '%gas stove%' OR r.t LIKE '%mixer repair%' OR r.t LIKE '%appliance repair%' THEN 'RO & Appliance Repair'
        WHEN r.t LIKE '%solar%' THEN 'Solar'
        WHEN r.t LIKE '%interior%' OR r.t LIKE '%architect%' THEN 'Interior Designer'
        WHEN r.t LIKE '%tv technician%' OR r.t LIKE '%tv repair%' THEN 'TV Technician'
        WHEN r.t LIKE '%beautician%' OR r.t LIKE '%salon%' OR r.t LIKE '%parlour%' OR r.t LIKE '%parlor%' THEN 'Beautician'
        WHEN r.t LIKE '%cook%' OR r.t LIKE '%khansama%' OR r.t LIKE '%chef%' THEN 'Cook'
        WHEN r.t LIKE '%tutor%' OR r.t LIKE '%tuition%' OR r.t LIKE '%tution%' OR r.t LIKE '%teacher%' OR r.t LIKE '%coaching%' THEN 'Tutor'
        WHEN r.t LIKE '%photographer%' OR r.t LIKE '%photo%' OR r.t LIKE '%videographer%' THEN 'Photographer'
        ELSE category
      END
    WHERE id = r.id;
  END LOOP;
END $$;

-- 12. HOME SECTIONS (admin-controlled listing sections shown on the home screen)
-- Admin can enable/disable, reorder, add, and remove these. The home screen shows
-- a horizontal carousel of the latest approved listings for each enabled section.
CREATE TABLE IF NOT EXISTS home_sections (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  title TEXT NOT NULL,                          -- display title, e.g. 'Local Services'
  section_type TEXT NOT NULL DEFAULT 'category', -- 'category' or 'type'
  section_value TEXT NOT NULL,                   -- e.g. 'Electrician' or 'Service'
  enabled BOOLEAN DEFAULT true,
  sort_order INT DEFAULT 0,
  created_at TIMESTAMPTZ DEFAULT now()
);

ALTER TABLE home_sections ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Public can view enabled home sections" ON home_sections
  FOR SELECT USING (enabled = true);

CREATE POLICY "Admins can manage home sections" ON home_sections
  FOR ALL USING (
    auth.role() = 'authenticated'
    AND (
      auth.jwt() ->> 'is_admin' = 'true'
      OR auth.jwt() ->> 'email' = '7398500509@onedistrict.app'
    )
  );

-- Seed default sections (only on first run)
INSERT INTO home_sections (title, section_type, section_value, enabled, sort_order)
SELECT * FROM (VALUES
  ('Local Services', 'type', 'Service', true, 1),
  ('Vehicles', 'type', 'Vehicle', true, 2),
  ('Properties', 'type', 'Property', true, 3),
  ('Businesses', 'type', 'Business', true, 4)
) AS v(title, section_type, section_value, enabled, sort_order)
WHERE NOT EXISTS (SELECT 1 FROM home_sections);

-- 13. HOME PAGE CATEGORY TILES (admin-controlled)
-- Controls which categories appear as TILES on the home page grid. Enabled ones
-- are shown as tiles on the home screen; disabled ones are only reachable under
-- the "Other" tile. The special 'Wedding & Events' group tile opens a screen
-- with all the wedding/event categories inside it. Safe to re-run: it resets
-- the list to the defaults below.
DELETE FROM home_sections;

INSERT INTO home_sections (title, section_type, section_value, enabled, sort_order) VALUES
  ('Properties',        'category', 'Properties',        true,  1),
  ('Vehicles',          'category', 'Vehicles',          true,  2),
  ('Business',          'category', 'Business',          true,  3),
  ('Restaurant',        'category', 'Restaurant',        true,  4),
  ('Sweet Shop',        'category', 'Sweet Shop',        true,  5),
  ('Electrician',       'category', 'Electrician',       true,  6),
  ('Plumber',           'category', 'Plumber',           true,  7),
  ('Carpenter',         'category', 'Carpenter',         true,  8),
  ('Driver',            'category', 'Driver',            true,  9),
  ('Grocery & Kirana',  'category', 'Grocery & Kirana',  true,  10),
  ('Wedding & Events',  'group',    'wedding',           true,  11),
  ('Bakery',            'category', 'Bakery',            false, 100),
  ('Catering',          'category', 'Catering',          false, 101),
  ('Decoration',        'category', 'Decoration',        false, 102),
  ('Event Planner',     'category', 'Event Planner',     false, 103),
  ('Tent House',        'category', 'Tent House',        false, 104),
  ('Banquet Hall',      'category', 'Banquet Hall',      false, 105),
  ('DJ & Sound',        'category', 'DJ & Sound',        false, 106),
  ('Photographer',      'category', 'Photographer',      false, 107),
  ('Travels & Taxi',    'category', 'Travels & Taxi',    false, 108),
  ('Pharmacy & Medical','category', 'Pharmacy & Medical',false, 109),
  ('Hardware Shop',     'category', 'Hardware Shop',     false, 110),
  ('Clothing & Fashion','category', 'Clothing & Fashion',false, 111),
  ('Hotel & Lodge',     'category', 'Hotel & Lodge',     false, 112),
  ('Electronics Shop',  'category', 'Electronics Shop',  false, 113),
  ('Gym & Fitness',     'category', 'Gym & Fitness',     false, 114),
  ('POP Worker',        'category', 'POP Worker',        false, 115),
  ('Metal Worker',      'category', 'Metal Worker',      false, 116),
  ('Painter',           'category', 'Painter',           false, 117),
  ('Mason',             'category', 'Mason',             false, 118),
  ('Welder',            'category', 'Welder',            false, 119),
  ('AC Repair',         'category', 'AC Repair',         false, 120),
  ('Mobile Repair',     'category', 'Mobile Repair',     false, 121),
  ('Tailor',            'category', 'Tailor',            false, 122),
  ('Mechanic',          'category', 'Mechanic',          false, 123),
  ('Beautician',        'category', 'Beautician',        false, 124),
  ('Cook',              'category', 'Cook',              false, 125),
  ('Tutor',             'category', 'Tutor',             false, 126),
  ('Makeup',            'category', 'Makeup',            false, 127),
  ('Fireworks',         'category', 'Fireworks',         false, 128),
  ('Pandit Ji',         'category', 'Pandit Ji',         false, 129),
  ('Daily Worker',      'category', 'Daily Worker',      false, 130),
  ('CCTV & Security',   'category', 'CCTV & Security',   false, 131),
  ('RO & Appliance Repair','category', 'RO & Appliance Repair', false, 132),
  ('Solar',             'category', 'Solar',             false, 133),
  ('Interior Designer', 'category', 'Interior Designer', false, 134),
  ('TV Technician',     'category', 'TV Technician',     false, 135);

-- 14. RECATEGORIZE 'Lawn' LISTINGS TO 'Banquet Hall' (run after Section 11/13)
-- The 'Lawn' category was renamed to 'Banquet Hall'. Fix any listings that were
-- previously categorized as Lawn, and any that still carry the old 'Lawn' value.
UPDATE listings SET category = 'Banquet Hall' WHERE category = 'Lawn';

-- 15. NEW WEDDING/EVENT CATEGORIES: Makeup, Fireworks, Pandit Ji
-- Re-categorize listings matching these keywords (this also fixes listings that an
-- earlier run of Section 11 may have put into 'Beautician' etc.). Safe to re-run.
UPDATE listings SET category = 'Makeup'
  WHERE LOWER(title) LIKE '%makeup%' OR LOWER(title) LIKE '%make-up%' OR LOWER(title) LIKE '%bridal%';
UPDATE listings SET category = 'Fireworks'
  WHERE LOWER(title) LIKE '%firework%' OR LOWER(title) LIKE '%cracker%' OR LOWER(title) LIKE '%patakha%';
UPDATE listings SET category = 'Pandit Ji'
  WHERE LOWER(title) LIKE '%pandit%' OR LOWER(title) LIKE '%purohit%' OR LOWER(title) LIKE '%pooja%' OR LOWER(title) LIKE '%puja%' OR LOWER(title) LIKE '%priest%';

-- 16. FUZZY SEARCH (typo-tolerant search) — run in the Supabase SQL Editor
-- Lets the Search screen find listings even when the spelling is a bit wrong,
-- e.g. "plomber" still finds "Plumber", "electrishan" finds "Electrician".
-- Uses the pg_trgm extension's trigram similarity + the normal %LIKE% match.
-- Safe to re-run (CREATE OR REPLACE FUNCTION).
CREATE EXTENSION IF NOT EXISTS pg_trgm;

CREATE OR REPLACE FUNCTION search_listings(search_query TEXT)
RETURNS SETOF listings
LANGUAGE sql
STABLE
AS $$
  SELECT * FROM listings
  WHERE status = 'approved'
    AND (
      title ILIKE '%' || search_query || '%'
      OR location ILIKE '%' || search_query || '%'
      OR category ILIKE '%' || search_query || '%'
      OR word_similarity(lower(title), lower(search_query)) > 0.3
      OR similarity(lower(coalesce(location, '')), lower(search_query)) > 0.3
      OR similarity(lower(coalesce(category, '')), lower(search_query)) > 0.3
    )
  ORDER BY
    CASE WHEN title ILIKE '%' || search_query || '%' THEN 0 ELSE 1 END,
    word_similarity(lower(title), lower(search_query)) DESC,
    created_at DESC
  LIMIT 100;
$$;

-- 18. REVIEW EDIT/DELETE + AVERAGE RATING ON LISTING CARDS
-- Lets users edit/delete their own reviews, lets the admin delete any review,
-- and stores a pre-computed average rating per listing so cards can show
-- something like "4.2 ★ (5)" without a query per card. Safe to re-run.

-- Store average rating + count directly on the listing row.
ALTER TABLE listings ADD COLUMN IF NOT EXISTS avg_rating DOUBLE PRECISION DEFAULT 0;
ALTER TABLE listings ADD COLUMN IF NOT EXISTS rating_count INT DEFAULT 0;

-- Recompute a single listing's rating snapshot. NEVER throws: a snapshot
-- problem must never block adding/editing/deleting a review.
CREATE OR REPLACE FUNCTION refresh_listing_rating(the_listing_id BIGINT)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER SET search_path = ''
AS $$
BEGIN
  BEGIN
    UPDATE public.listings
    SET rating_count = (
          SELECT count(*)::int FROM public.listing_reviews WHERE listing_id = the_listing_id
        ),
        avg_rating = (
          SELECT COALESCE(round(avg(rating)::numeric, 1), 0)
          FROM public.listing_reviews WHERE listing_id = the_listing_id
        )
    WHERE id = the_listing_id;
  EXCEPTION WHEN OTHERS THEN
    NULL;
  END;
END;
$$;

-- Trigger to keep the snapshot fresh on every review insert/update/delete.
-- NEVER throws, so it can never roll back the review operation itself.
CREATE OR REPLACE FUNCTION trg_refresh_listing_rating()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER SET search_path = ''
AS $$
BEGIN
  BEGIN
    PERFORM refresh_listing_rating(COALESCE(NEW.listing_id, OLD.listing_id));
  EXCEPTION WHEN OTHERS THEN
    NULL;
  END;
  RETURN COALESCE(NEW, OLD);
END;
$$;

DROP TRIGGER IF EXISTS listing_reviews_rating_trigger ON listing_reviews;
CREATE TRIGGER listing_reviews_rating_trigger
  AFTER INSERT OR UPDATE OR DELETE ON listing_reviews
  FOR EACH ROW EXECUTE FUNCTION trg_refresh_listing_rating();

-- Backfill snapshot for listings that already have reviews.
DO $$
DECLARE
  r RECORD;
BEGIN
  FOR r IN SELECT DISTINCT listing_id FROM listing_reviews WHERE listing_id IS NOT NULL LOOP
    PERFORM refresh_listing_rating(r.listing_id);
  END LOOP;
END $$;

-- Users can update their OWN review (rating + comment).
DROP POLICY IF EXISTS "Users can update own reviews" ON listing_reviews;
CREATE POLICY "Users can update own reviews" ON listing_reviews
  FOR UPDATE USING (auth.uid() = user_id)
  WITH CHECK (auth.uid() = user_id AND rating BETWEEN 1 AND 5);

-- Users can delete their OWN review.
DROP POLICY IF EXISTS "Users can delete own reviews" ON listing_reviews;
CREATE POLICY "Users can delete own reviews" ON listing_reviews
  FOR DELETE USING (auth.uid() = user_id);

-- Admin can delete any review (email OR is_admin claim, incl. user_metadata).
DROP POLICY IF EXISTS "Admins can delete reviews" ON listing_reviews;
CREATE POLICY "Admins can delete reviews" ON listing_reviews
  FOR DELETE USING (
    auth.role() = 'authenticated'
    AND (
      auth.jwt() ->> 'is_admin' = 'true'
      OR auth.jwt() -> 'user_metadata' ->> 'is_admin' = 'true'
      OR auth.jwt() ->> 'email' = '7398500509@onedistrict.app'
    )
  );

-- delete_review(): lets the app delete a review if the caller is the review
-- owner or the admin, without worrying about RLS. Returns true on success.
CREATE OR REPLACE FUNCTION delete_review(review_id BIGINT)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER SET search_path = ''
AS $$
DECLARE
  is_admin boolean;
BEGIN
  SELECT
    (auth.jwt() ->> 'is_admin' = 'true')
    OR (auth.jwt() -> 'user_metadata' ->> 'is_admin' = 'true')
    OR (auth.jwt() ->> 'email' = '7398500509@onedistrict.app')
  INTO is_admin;

  IF NOT EXISTS (
    SELECT 1 FROM public.listing_reviews
    WHERE id = review_id
      AND (auth.uid() = user_id OR is_admin)
  ) THEN
    RETURN false;
  END IF;

  DELETE FROM public.listing_reviews WHERE id = review_id;
  RETURN true;
END;
$$;

GRANT EXECUTE ON FUNCTION delete_review(bigint) TO authenticated;

GRANT EXECUTE ON FUNCTION search_listings(text) TO anon, authenticated;

-- 17. LISTING EXPIRY & RENEWAL (30-day listing span)
-- Every listing is live for 30 days from when it is added. 3 days before a
-- listing expires the app shows the owner a renew notification. Renewing a
-- listing extends its expiry by another 30 days. The app is free right now so
-- renewing happens instantly; a payment gateway check will be added here later.
-- Safe to re-run (CREATE OR REPLACE / IF NOT EXISTS).

-- Add the expiry column.
ALTER TABLE listings ADD COLUMN IF NOT EXISTS expires_at TIMESTAMPTZ;

-- Backfill existing listings: live for 30 days from their creation date.
UPDATE listings SET expires_at = COALESCE(created_at, now()) + interval '30 days'
  WHERE expires_at IS NULL;

-- New listings automatically expire 30 days after creation.
ALTER TABLE listings ALTER COLUMN expires_at SET DEFAULT (now() + interval '30 days');

-- Renew a listing: +30 days from the current expiry (renewing early never wastes days).
-- Allowed for the listing owner OR the admin (so the admin panel can renew any listing).
-- Returns true on success, false otherwise.
-- THIS IS WHERE THE PAYMENT GATEWAY CHECK GOES WHEN THE APP STARTS CHARGING.
CREATE OR REPLACE FUNCTION renew_listing(listing_id BIGINT)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER SET search_path = ''
AS $$
DECLARE
  is_admin boolean;
BEGIN
  SELECT
    (auth.jwt() ->> 'is_admin' = 'true')
    OR (auth.jwt() -> 'user_metadata' ->> 'is_admin' = 'true')
    OR (auth.jwt() ->> 'email' = '7398500509@onedistrict.app')
  INTO is_admin;

  IF NOT EXISTS (
    SELECT 1 FROM public.listings
    WHERE id = listing_id AND (user_id = auth.uid() OR is_admin)
  ) THEN
    RETURN false;
  END IF;

  UPDATE public.listings
  SET expires_at = GREATEST(COALESCE(expires_at, now()), now()) + interval '30 days'
  WHERE id = listing_id;

  RETURN true;
END;
$$;

GRANT EXECUTE ON FUNCTION renew_listing(bigint) TO authenticated;

-- Hide expired listings from search results.
CREATE OR REPLACE FUNCTION search_listings(search_query TEXT)
RETURNS SETOF listings
LANGUAGE sql
STABLE
AS $$
  SELECT * FROM listings
  WHERE status = 'approved'
    AND (expires_at IS NULL OR expires_at > now())
    AND (
      title ILIKE '%' || search_query || '%'
      OR location ILIKE '%' || search_query || '%'
      OR category ILIKE '%' || search_query || '%'
      OR word_similarity(lower(title), lower(search_query)) > 0.3
      OR similarity(lower(coalesce(location, '')), lower(search_query)) > 0.3
      OR similarity(lower(coalesce(category, '')), lower(search_query)) > 0.3
    )
  ORDER BY
    CASE WHEN title ILIKE '%' || search_query || '%' THEN 0 ELSE 1 END,
    word_similarity(lower(title), lower(search_query)) DESC,
    created_at DESC
  LIMIT 100;
$$;

-- 19. RECATEGORIZE REPAIR / SERVICE / BUSINESS LISTINGS INTO MATCHING CATEGORIES
-- Run this in the Supabase SQL Editor. Safe to re-run.
-- Moves vehicle-repair listings to Mechanic, merges PVC work into POP Worker,
-- and files everything else into the best-matching existing/new category.
-- Also renews the expired listings that this cleanup touches so they show again.

-- 19a. Home sections for the new categories (skips rows that already exist).
INSERT INTO home_sections (title, section_type, section_value, enabled, sort_order)
SELECT * FROM (VALUES
  ('Daily Worker',      'category', 'Daily Worker',      false, 130),
  ('CCTV & Security',   'category', 'CCTV & Security',   false, 131),
  ('RO & Appliance Repair','category', 'RO & Appliance Repair', false, 132),
  ('Solar',             'category', 'Solar',             false, 133),
  ('Interior Designer', 'category', 'Interior Designer', false, 134),
  ('TV Technician',     'category', 'TV Technician',     false, 135)
) AS v(title, section_type, section_value, enabled, sort_order)
WHERE NOT EXISTS (
  SELECT 1 FROM home_sections
  WHERE section_type = 'category' AND section_value = v.section_value
);

-- 19a2. Show the Mechanic tile on the home grid.
UPDATE home_sections SET enabled = true
WHERE section_type = 'category' AND section_value = 'Mechanic';

-- 19b. Re-file listings (approved + pending) by title keyword.
-- Order matters: more specific rules come first so a listing always lands
-- in the single best category (e.g. "steel railing ... aluminium" -> Metal Worker,
-- not POP Worker, even though the title also mentions PVC).
DO $$
DECLARE
  r RECORD;
BEGIN
  FOR r IN
    SELECT id, LOWER(title) AS t
    FROM listings
    WHERE status IN ('approved', 'pending')
  LOOP
    UPDATE listings SET category =
      CASE
        WHEN r.t LIKE '%bike repair%' OR r.t LIKE '%car repair%' OR r.t LIKE '%car repairing%'
          OR r.t LIKE '%vehicle repair%' OR r.t LIKE '%auto repair%' OR r.t LIKE '%auto garage%'
          OR r.t LIKE '%garage%' OR r.t LIKE '%motorcycle repair%' OR r.t LIKE '%scooter repair%'
          OR r.t LIKE '%mechanic%' OR r.t LIKE '%workshop%' OR r.t LIKE '%servicing%' THEN 'Mechanic'
        WHEN r.t LIKE '%ac & ro%' OR r.t LIKE '%ac repair%' OR r.t LIKE '%a/c repair%'
          OR r.t LIKE '%air conditioner%' OR r.t LIKE '%cooler%' THEN 'AC Repair'
        WHEN r.t LIKE '%almunium%' OR r.t LIKE '%aluminium%' OR r.t LIKE '%aluminum%'
          OR r.t LIKE '%steel%' OR r.t LIKE '%railing%' OR r.t LIKE '%metal%' OR r.t LIKE '%loha%'
          OR r.t LIKE '%fabrication%' THEN 'Metal Worker'
        WHEN r.t LIKE '%pop worker%' OR r.t LIKE '%popworker%' OR r.t LIKE '%pop work%'
          OR r.t LIKE '%pop ceiling%' OR r.t LIKE '%pop fall%' OR r.t LIKE '%gypsum%'
          OR r.t LIKE '%false ceiling%' OR r.t LIKE '%pvc%' THEN 'POP Worker'
        WHEN r.t LIKE '%tutor%' OR r.t LIKE '%tuition%' OR r.t LIKE '%tution%'
          OR r.t LIKE '%teacher%' OR r.t LIKE '%coaching%' THEN 'Tutor'
        WHEN r.t LIKE '%restaurant%' OR r.t LIKE '%resturant%' OR r.t LIKE '%dhaba%' THEN 'Restaurant'
        WHEN r.t LIKE '%travel%' OR r.t LIKE '%taxi%' OR r.t LIKE '%cab%' THEN 'Travels & Taxi'
        WHEN r.t LIKE '%medical%' OR r.t LIKE '%pharmacy%' OR r.t LIKE '%medicine%'
          OR r.t LIKE '%pathology%' OR r.t LIKE '%clinic%' THEN 'Pharmacy & Medical'
        WHEN r.t LIKE '%daily worker%' OR r.t LIKE '%daily labour%' OR r.t LIKE '%daily labor%'
          OR r.t LIKE '%mazdoor%' THEN 'Daily Worker'
        WHEN r.t LIKE '%cctv%' OR r.t LIKE '%security service%' THEN 'CCTV & Security'
        WHEN r.t LIKE '%ro filter%' OR r.t LIKE '%r.o%' OR r.t LIKE '%ro service%'
          OR r.t LIKE '%gas stove%' OR r.t LIKE '%mixer repair%' OR r.t LIKE '%appliance repair%' THEN 'RO & Appliance Repair'
        WHEN r.t LIKE '%solar%' THEN 'Solar'
        WHEN r.t LIKE '%interior%' OR r.t LIKE '%architect%' THEN 'Interior Designer'
        WHEN r.t LIKE '%tv technician%' OR r.t LIKE '%tv repair%' THEN 'TV Technician'
        ELSE category
      END
    WHERE id = r.id;
  END LOOP;
END $$;

-- 19c. Renew the expired approved listings this cleanup touches so they show again.
-- 30 days from today (renewing early never wastes days).
UPDATE listings SET expires_at = GREATEST(COALESCE(expires_at, now()), now()) + interval '30 days'
WHERE id IN (
  52, 53, 54, 55, 56, 57, 61, 62, 63,        -- CCTV + Daily Worker
  70, 71, 72, 73, 75, 76,                    -- PVC/POP + vehicle repair
  78, 79, 80, 81, 84, 85, 86, 87,            -- Daily Worker + TV Technician + vehicle repair
  126, 127, 128, 129, 130, 190               -- vehicle repair + PVC
);



