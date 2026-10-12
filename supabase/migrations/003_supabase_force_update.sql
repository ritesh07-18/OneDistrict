-- Force Update System
-- Run this entire file in your Supabase SQL Editor (Dashboard > SQL Editor)
--
-- The app fetches this single config row at startup (and when it returns to
-- the foreground) and compares the installed version against latest_version /
-- min_version:
--   * installed < latest_version  AND force_update = true  -> FORCED update
--   * installed < min_version                              -> FORCED update
--   * installed < latest_version (otherwise)               -> optional update
--
-- AFTER PUBLISHING A NEW VERSION, UPDATE THIS ROW so old app versions get
-- forced to update. Example:
--
--   UPDATE app_updates
--   SET latest_version = '1.0.4',
--       min_version    = '1.0.4',
--       force_update   = true,
--       updated_at     = now()
--   WHERE id = (SELECT id FROM app_updates WHERE active = true ORDER BY id LIMIT 1);
--   -- OR, if you only keep a single active row:
--   -- UPDATE app_updates SET latest_version='1.0.4', min_version='1.0.4',
--   --   force_update=true, updated_at=now() WHERE active = true;
--
-- If an update is required, the admin can also push a notification to every
-- registered device (see the admin "Force Update" screen + send-notification
-- edge function) so users hear about it even before opening the app.
-- Safe to re-run (CREATE TABLE IF NOT EXISTS).

CREATE TABLE IF NOT EXISTS app_updates (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  latest_version TEXT NOT NULL DEFAULT '1.0.0',
  min_version TEXT NOT NULL DEFAULT '1.0.0',
  force_update BOOLEAN NOT NULL DEFAULT false,
  update_url TEXT DEFAULT '',
  title_en TEXT DEFAULT 'New update available',
  title_hi TEXT DEFAULT E'\u0928\u092F\u093E \u0905\u092A\u0921\u0947\u091F \u0909\u092A\u0932\u092C\u094D\u0927 \u0939\u0948',
  message_en TEXT DEFAULT '',
  message_hi TEXT DEFAULT '',
  active BOOLEAN NOT NULL DEFAULT true,
  updated_at TIMESTAMPTZ DEFAULT now()
);

ALTER TABLE app_updates ENABLE ROW LEVEL SECURITY;

-- Anyone (including logged-out users) can read the update config so the app can
-- force an update before the user is even asked to log in.
DROP POLICY IF EXISTS "Anyone can read active app updates" ON app_updates;
CREATE POLICY "Anyone can read active app updates" ON app_updates
  FOR SELECT USING (active = true);

-- Only admins can change the update config.
DROP POLICY IF EXISTS "Admins can manage app updates" ON app_updates;
CREATE POLICY "Admins can manage app updates" ON app_updates
  FOR ALL USING (
    auth.role() = 'authenticated'
    AND (
      auth.jwt() ->> 'is_admin' = 'true'
      OR auth.jwt() -> 'user_metadata' ->> 'is_admin' = 'true'
      OR auth.jwt() ->> 'email' = '7398500509@onedistrict.app'
    )
  )
  WITH CHECK (
    auth.role() = 'authenticated'
    AND (
      auth.jwt() ->> 'is_admin' = 'true'
      OR auth.jwt() -> 'user_metadata' ->> 'is_admin' = 'true'
      OR auth.jwt() ->> 'email' = '7398500509@onedistrict.app'
    )
  );

-- Seed a single default config row so the app always has something to read.
INSERT INTO app_updates (latest_version, min_version, active)
SELECT '1.0.0', '1.0.0', true
WHERE NOT EXISTS (SELECT 1 FROM app_updates);
