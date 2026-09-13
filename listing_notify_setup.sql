-- ============================================================
-- NEW LISTING NOTIFICATION  (automatic, for EVERYONE)
-- Run in Supabase SQL Editor. Safe to re-run.
--
-- Whenever a NEW classified listing goes live (status = 'approved')
-- in ANY category (plumber, business, property, vehicle, service...),
-- every user is notified automatically with the listing's category.
--
-- How it works:
--   1) A database trigger fires when a listing is approved.
--   2) It inserts a row into the `notifications` table (listing_id
--      included). All signed-in apps are subscribed to realtime
--      inserts on that table, so EVERY open app shows the
--      notification instantly.
--   3) The app shows a tappable notification — tapping it opens the
--      newly added listing.
--
--   Section 4 (OPTIONAL) adds a real system push (FCM) to all
--   devices even when the app is closed — only if you uncomment it
--   and fill in the placeholders.
-- ============================================================

-- 1. Extra column so the app knows which listing to open on tap.
ALTER TABLE notifications ADD COLUMN IF NOT EXISTS listing_id BIGINT;

-- 2. Trigger function: fires when any listing becomes approved.
CREATE OR REPLACE FUNCTION fn_listing_notify()
RETURNS TRIGGER LANGUAGE plpgsql SECURITY DEFINER AS $$
DECLARE
  v_category TEXT;
BEGIN
  -- Only notify for listings that are actually live.
  IF NEW.status <> 'approved' THEN
    RETURN NEW;
  END IF;
  -- Skip when an already-approved listing is just edited/renewed.
  IF TG_OP = 'UPDATE' AND OLD.status = 'approved' THEN
    RETURN NEW;
  END IF;

  v_category := COALESCE(NULLIF(NEW.category, ''), NEW.type, 'listing');

  INSERT INTO notifications (title, body, notification_type, listing_id)
  VALUES (
    'New ' || v_category || ' listing',
    'A new listing has been added in the ' || v_category || ' category.',
    'NEW_LISTING',
    NEW.id
  );

  RETURN NEW;
END $$;

DROP TRIGGER IF EXISTS trg_listing_notify ON listings;
CREATE TRIGGER trg_listing_notify
  AFTER INSERT OR UPDATE OF status ON listings
  FOR EACH ROW EXECUTE FUNCTION fn_listing_notify();

-- ============================================================
-- 3. (OPTIONAL) REAL PUSH notofication to every device, even when
--    the app is closed. Requires:
--      * pg_net extension (Pro/Team or enabled on free tier), AND
--      * the `send-notification` edge function already deployed
--        (the app uses it from the admin notification center).
--    Uncomment, replace <PROJECT_REF> and <SERVICE_ROLE_KEY>, run.
-- ============================================================
--
-- CREATE EXTENSION IF NOT EXISTS pg_net;
--
-- CREATE OR REPLACE FUNCTION fn_listing_push()
-- RETURNS TRIGGER LANGUAGE plpgsql SECURITY DEFINER AS $$
-- DECLARE
--   v_category TEXT;
-- BEGIN
--   IF NEW.status <> 'approved' THEN RETURN NEW; END IF;
--   IF TG_OP = 'UPDATE' AND OLD.status = 'approved' THEN RETURN NEW; END IF;
--   v_category := COALESCE(NULLIF(NEW.category, ''), NEW.type, 'listing');
--   PERFORM net.http_post(
--     url := 'https://<PROJECT_REF>.supabase.co/functions/v1/send-notification',
--     headers := jsonb_build_object(
--       'Content-Type', 'application/json',
--       'apikey', '<SERVICE_ROLE_KEY>',
--       'Authorization', 'Bearer <SERVICE_ROLE_KEY>'
--     ),
--     body := jsonb_build_object(
--       'title', 'New ' || v_category || ' listing',
--       'body', 'A new listing has been added in the ' || v_category || ' category.',
--       'data', jsonb_build_object('listing_id', NEW.id)
--     )
--   );
--   RETURN NEW;
-- END $$;
--
-- DROP TRIGGER IF EXISTS trg_listing_push ON listings;
-- CREATE TRIGGER trg_listing_push
--   AFTER INSERT OR UPDATE OF status ON listings
--   FOR EACH ROW EXECUTE FUNCTION fn_listing_push();
--
-- Check delivery in realtime: the app also shows the notification as
-- a banner snackbar (tap to open the listing) regardless of FCM.

-- 4. Verify what you ran:
SELECT listing_id, title, body, notification_type, created_at
FROM notifications
WHERE notification_type = 'NEW_LISTING'
ORDER BY created_at DESC LIMIT 10;