-- ============================================================
-- EXPIRY & RENEWAL MANAGEMENT SETUP
-- Run this entire file in your Supabase SQL Editor (Dashboard > SQL Editor).
-- Safe to re-run (CREATE IF NOT EXISTS / CREATE OR REPLACE).
--
-- Adds automated expiry tracking, owner self-renewal, reminder
-- notification system, and subscription-ready architecture.
-- ============================================================

-- 1. ADD NEW COLUMNS TO LISTINGS TABLE
-- ============================================================

-- When listing became approved/active (NOT created_at which is when user submitted)
ALTER TABLE listings ADD COLUMN IF NOT EXISTS activated_at TIMESTAMPTZ;

-- When listing was last renewed
ALTER TABLE listings ADD COLUMN IF NOT EXISTS last_renewed_at TIMESTAMPTZ;

-- How many times listing has been renewed (for analytics + future subscription tiers)
ALTER TABLE listings ADD COLUMN IF NOT EXISTS renewal_count INT DEFAULT 0;

-- Future subscription tier: 'free' (default, 30-day), 'basic', 'premium'
-- Kept as TEXT so we can add payment integration later without schema changes
ALTER TABLE listings ADD COLUMN IF NOT EXISTS plan_type TEXT DEFAULT 'free';

-- Owner phone for notification targeting (denormalized for edge function access)
-- Already exists as 'phone' column in listings

-- 2. BACKFILL EXISTING DATA
-- ============================================================

-- Set activated_at for listings that were approved but never had it set
UPDATE listings
SET activated_at = COALESCE(created_at, now())
WHERE activated_at IS NULL AND status = 'approved';

-- Ensure all approved listings have an expires_at (set to created_at + 30 days if missing)
UPDATE listings
SET expires_at = COALESCE(created_at, now()) + interval '30 days'
WHERE expires_at IS NULL AND status = 'approved';

-- 3. EXPIRY NOTIFICATION LOG TABLE
-- Prevents duplicate notifications for the same listing + reminder type
-- ============================================================

CREATE TABLE IF NOT EXISTS expiry_notifications (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  listing_id BIGINT REFERENCES listings(id) ON DELETE CASCADE,
  reminder_type TEXT NOT NULL,  -- '7_days', '3_days', '1_day', 'expired'
  sent_at TIMESTAMPTZ DEFAULT now(),
  UNIQUE(listing_id, reminder_type)
);

ALTER TABLE expiry_notifications ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Admins can manage expiry notifications" ON expiry_notifications;
CREATE POLICY "Admins can manage expiry notifications" ON expiry_notifications
  FOR ALL USING (
    auth.role() = 'authenticated'
    AND (
      auth.jwt() ->> 'is_admin' = 'true'
      OR auth.jwt() ->> 'email' = '7398500509@onedistrict.app'
    )
  );

DROP POLICY IF EXISTS "Service role can insert expiry notifications" ON expiry_notifications;
CREATE POLICY "Service role can insert expiry notifications" ON expiry_notifications
  FOR INSERT WITH CHECK (auth.role() = 'service_role');

DROP POLICY IF EXISTS "Admins can read expiry notifications" ON expiry_notifications;
CREATE POLICY "Admins can read expiry notifications" ON expiry_notifications
  FOR SELECT USING (
    auth.role() = 'authenticated'
    AND (
      auth.jwt() ->> 'is_admin' = 'true'
      OR auth.jwt() ->> 'email' = '7398500509@onedistrict.app'
    )
  );

CREATE INDEX IF NOT EXISTS idx_expiry_notifications_listing ON expiry_notifications(listing_id);

-- 4. VIEW: LISTING EXPIRY STATUS
-- Computed status column based on current time + days until expiry
-- ============================================================

CREATE OR REPLACE VIEW v_listing_expiry_status AS
SELECT
  l.id,
  l.user_id,
  l.title,
  l.type,
  l.category,
  l.location,
  l.phone,
  l.status AS listing_status,
  l.expires_at,
  l.activated_at,
  l.last_renewed_at,
  l.renewal_count,
  l.plan_type,
  l.featured,
  l.created_at,
  CASE
    WHEN l.status != 'approved' THEN l.status
    WHEN l.expires_at IS NULL THEN 'active'
    WHEN l.expires_at <= now() THEN 'expired'
    WHEN l.expires_at <= now() + interval '7 days' THEN 'expiring_soon'
    ELSE 'active'
  END AS expiry_status,
  CASE
    WHEN l.expires_at IS NULL THEN NULL
    ELSE EXTRACT(DAY FROM (l.expires_at - now()))::int
  END AS days_remaining
FROM listings l;

GRANT SELECT ON v_listing_expiry_status TO anon, authenticated;

-- 5. FUNCTION: RENEW LISTING FOR OWNER (self-service)
-- ============================================================

CREATE OR REPLACE FUNCTION renew_listing_for_owner(listing_id BIGINT)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  is_owner BOOLEAN;
  is_admin BOOLEAN;
BEGIN
  -- Check ownership or admin
  SELECT EXISTS(SELECT 1 FROM listings WHERE id = listing_id AND user_id = auth.uid()) INTO is_owner;
  SELECT EXISTS(
    SELECT 1 FROM auth.users
    WHERE id = auth.uid()
    AND (
      raw_user_meta_data ->> 'is_admin' = 'true'
      OR email = '7398500509@onedistrict.app'
    )
  ) INTO is_admin;

  IF NOT is_owner AND NOT is_admin THEN
    RETURN false;
  END IF;

  -- Extend by 30 days from max(expires_at, now()) so early renewal never wastes days
  UPDATE listings
  SET
    expires_at = GREATEST(COALESCE(expires_at, now()), now()) + interval '30 days',
    last_renewed_at = now(),
    renewal_count = COALESCE(renewal_count, 0) + 1,
    status = 'approved'
  WHERE id = listing_id;

  -- Log the renewal notification
  INSERT INTO expiry_notifications (listing_id, reminder_type)
  VALUES (listing_id, 'renewed')
  ON CONFLICT (listing_id, reminder_type) DO UPDATE SET sent_at = now();

  RETURN true;
END;
$$;

GRANT EXECUTE ON FUNCTION renew_listing_for_owner(BIGINT) TO authenticated;

-- 6. FUNCTION: CHECK AND SEND EXPIRY REMINDERS
-- Called by pg_cron or the app to check for listings needing reminders
-- Returns count of reminders sent
-- ============================================================

CREATE OR REPLACE FUNCTION check_expiry_reminders()
RETURNS INT
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  reminder RECORD;
  days_until INT;
  reminder_type TEXT;
  title TEXT;
  body TEXT;
  sent_count INT := 0;
BEGIN
  FOR reminder IN
    SELECT l.id AS listing_id, l.title AS listing_title, l.expires_at, l.user_id
    FROM listings l
    WHERE l.status = 'approved'
      AND l.expires_at IS NOT NULL
      AND l.expires_at > now()
      AND l.expires_at <= now() + interval '8 days'
  LOOP
    days_until := EXTRACT(DAY FROM (reminder.expires_at - now()))::int;

    -- Determine reminder type
    IF days_until = 0 THEN
      reminder_type := 'expired';
    ELSIF days_until = 1 THEN
      reminder_type := '1_day';
    ELSIF days_until <= 3 THEN
      reminder_type := '3_days';
    ELSIF days_until <= 7 THEN
      reminder_type := '7_days';
    ELSE
      CONTINUE;
    END IF;

    -- Skip if already sent
    IF EXISTS(
      SELECT 1 FROM expiry_notifications
      WHERE listing_id = reminder.listing_id AND reminder_type = expiry_notifications.reminder_type
    ) THEN
      CONTINUE;
    END IF;

    -- Build notification message
    IF reminder_type = 'expired' THEN
      title := 'Listing Expired';
      body := '"' || reminder.listing_title || '" has expired. Renew now to keep it visible to customers.';
    ELSIF reminder_type = '1_day' THEN
      title := 'Listing Expiring Tomorrow';
      body := '"' || reminder.listing_title || '" expires tomorrow. Renew it to keep it live.';
    ELSIF reminder_type = '3_days' THEN
      title := 'Listing Expiring Soon';
      body := '"' || reminder.listing_title || '" expires in ' || days_until || ' days. Renew to avoid disruption.';
    ELSE
      title := 'Expiry Reminder';
      body := '"' || reminder.listing_title || '" expires in ' || days_until || ' days. Tap "Renew" to extend for 30 more days.';
    END IF;

    -- Insert into notifications table (picked up by the real-time listener + FCM)
    INSERT INTO notifications (title, body, sent_by)
    VALUES (title, body, reminder.user_id);

    -- Log that we sent this reminder
    INSERT INTO expiry_notifications (listing_id, reminder_type)
    VALUES (reminder.listing_id, reminder_type)
    ON CONFLICT (listing_id, reminder_type) DO NOTHING;

    sent_count := sent_count + 1;
  END LOOP;

  RETURN sent_count;
END;
$$;

GRANT EXECUTE ON FUNCTION check_expiry_reminders() TO service_role;

-- 7. FUNCTION: ADMIN BULK RENEW
-- Allows admin to renew multiple listings at once
-- ============================================================

CREATE OR REPLACE FUNCTION admin_bulk_renew(listing_ids BIGINT[])
RETURNS INT
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  lid BIGINT;
  renewed_count INT := 0;
  is_admin BOOLEAN;
BEGIN
  SELECT EXISTS(
    SELECT 1 FROM auth.users
    WHERE id = auth.uid()
    AND (
      raw_user_meta_data ->> 'is_admin' = 'true'
      OR email = '7398500509@onedistrict.app'
    )
  ) INTO is_admin;

  IF NOT is_admin THEN
    RETURN 0;
  END IF;

  FOREACH lid IN ARRAY listing_ids
  LOOP
    UPDATE listings
    SET
      expires_at = GREATEST(COALESCE(expires_at, now()), now()) + interval '30 days',
      last_renewed_at = now(),
      renewal_count = COALESCE(renewal_count, 0) + 1,
      status = 'approved'
    WHERE id = lid;

    IF FOUND THEN
      renewed_count := renewed_count + 1;
    END IF;
  END LOOP;

  RETURN renewed_count;
END;
$$;

GRANT EXECUTE ON FUNCTION admin_bulk_renew(BIGINT[]) TO authenticated;

-- 8. FUNCTION: ADMIN SET EXPIRY DATE
-- Allows admin to manually set an expiry date for a listing
-- ============================================================

CREATE OR REPLACE FUNCTION admin_set_expiry(listing_id BIGINT, new_expiry TIMESTAMPTZ)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  is_admin BOOLEAN;
BEGIN
  SELECT EXISTS(
    SELECT 1 FROM auth.users
    WHERE id = auth.uid()
    AND (
      raw_user_meta_data ->> 'is_admin' = 'true'
      OR email = '7398500509@onedistrict.app'
    )
  ) INTO is_admin;

  IF NOT is_admin THEN
    RETURN false;
  END IF;

  UPDATE listings
  SET expires_at = new_expiry
  WHERE id = listing_id;

  RETURN FOUND;
END;
$$;

GRANT EXECUTE ON FUNCTION admin_set_expiry(BIGINT, TIMESTAMPTZ) TO authenticated;

-- 9. UPDATE THE EXISTING renew_listing FUNCTION
-- Add last_renewed_at and renewal_count tracking
-- ============================================================

CREATE OR REPLACE FUNCTION renew_listing(listing_id BIGINT)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  is_owner BOOLEAN;
  is_admin BOOLEAN;
BEGIN
  SELECT EXISTS(SELECT 1 FROM listings WHERE id = listing_id AND user_id = auth.uid()) INTO is_owner;
  SELECT EXISTS(
    SELECT 1 FROM auth.users
    WHERE id = auth.uid()
    AND (
      raw_user_meta_data ->> 'is_admin' = 'true'
      OR email = '7398500509@onedistrict.app'
    )
  ) INTO is_admin;

  IF NOT is_owner AND NOT is_admin THEN
    RETURN false;
  END IF;

  UPDATE listings
  SET
    expires_at = GREATEST(COALESCE(expires_at, now()), now()) + interval '30 days',
    last_renewed_at = now(),
    renewal_count = COALESCE(renewal_count, 0) + 1
  WHERE id = listing_id;

  RETURN true;
END;
$$;

-- 10. UPDATE approve_listing trigger to set activated_at
-- IMPORTANT: The `expires_at` column has a DEFAULT of now()+30 days on INSERT,
-- so a listing submitted as 'pending' already gets an expiry that counts from
-- submission time. Without overwriting it here, a listing approved weeks after
-- submission would already be near/over expiry the moment it goes live. So on
-- the FIRST approval we ALWAYS restart the 30-day window from approval time.
-- ============================================================

CREATE OR REPLACE FUNCTION set_activated_at_on_approval()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
  IF NEW.status = 'approved' AND (OLD.status IS DISTINCT FROM 'approved') THEN
    NEW.activated_at := now();
    -- Always reset expiry on first approval (30 days from approval, not creation)
    NEW.expires_at := now() + interval '30 days';
    NEW.last_renewed_at := now();
    NEW.renewal_count := COALESCE(NEW.renewal_count, 0);
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_set_activated_at ON listings;
CREATE TRIGGER trg_set_activated_at
  BEFORE UPDATE ON listings
  FOR EACH ROW
  EXECUTE FUNCTION set_activated_at_on_approval();

-- 11. FIX EXISTING WRONG EXPIRY DATA
-- Listings that were already approved BEFORE the trigger existed had their
-- expires_at backfilled from created_at (or the INSERT default), so they may be
-- expiring within 7 days even though they were only recently approved.
-- This restarts the 30-day window from the actual approval time (activated_at)
-- ONLY where the current expiry is more than 7 days short of the expected
-- 30-day window after activation (i.e. the stale INSERT default is in play).
-- ============================================================

UPDATE listings
SET expires_at = GREATEST(COALESCE(activated_at, created_at, now()), now()) + interval '30 days',
    last_renewed_at = now()
WHERE status = 'approved'
  AND expires_at IS NOT NULL
  AND expires_at < now() + interval '7 days'
  AND activated_at IS NOT NULL
  AND expires_at < COALESCE(activated_at, created_at) + interval '23 days';
