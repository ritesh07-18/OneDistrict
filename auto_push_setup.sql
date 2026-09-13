-- ============================================================
-- Server-Side Auto Push Notifications Setup
-- Run this in Supabase SQL Editor to enable auto-push.
-- Safe to re-run (IF NOT EXISTS / OR REPLACE).
--
-- GOAL: push one random message to EVERY registered device
-- every ~3 hours automatically.
-- ============================================================

-- ════════════════════════════════════════════════════════════
-- STEP 0 (do this BEFORE running the SQL below):
--  1) Deploy the edge function (needs pg_cron to call it without a JWT):
--       supabase functions deploy auto-push-notifications --no-verify-jwt
--  2) In Supabase Dashboard > Edge Functions > auto-push-notifications > Edit:
--     add env var  FCM_SERVICE_ACCOUNT = <your Firebase service-account JSON
--     on a single line>  (Firebase Console > Project settings > Service accounts
--     > Generate new private key).
--  3) Users' devices must have pushed their FCM token to `device_tokens`
--     (the app does this automatically on login / when opening the app).
-- ════════════════════════════════════════════════════════════

-- 1. Notification pool: pre-written messages the server picks from
CREATE TABLE IF NOT EXISTS notification_pool (
  id BIGSERIAL PRIMARY KEY,
  title TEXT NOT NULL,
  body TEXT NOT NULL,
  active BOOLEAN DEFAULT true,
  created_at TIMESTAMPTZ DEFAULT now()
);

-- 2. Log of sent auto-push notifications
CREATE TABLE IF NOT EXISTS auto_push_log (
  id BIGSERIAL PRIMARY KEY,
  pool_message_id BIGINT REFERENCES notification_pool(id),
  title TEXT,
  body TEXT,
  sent_count INT DEFAULT 0,
  failed_count INT DEFAULT 0,
  sent_at TIMESTAMPTZ DEFAULT now()
);

-- 3. Enable the pg_cron and pg_net extensions (required for Option A).
-- pg_cron is available on all plans. pg_net requires Pro/Team plan;
-- if it fails, use Option B below.
CREATE EXTENSION IF NOT EXISTS pg_cron;
CREATE EXTENSION IF NOT EXISTS pg_net;

-- 4. RLS: only admins can manage the pool
ALTER TABLE notification_pool ENABLE ROW LEVEL SECURITY;
ALTER TABLE auto_push_log ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Admins can manage notification pool" ON notification_pool;
CREATE POLICY "Admins can manage notification pool" ON notification_pool
  FOR ALL USING (
    auth.uid() IN (
      SELECT id FROM auth.users
      WHERE raw_user_meta_data->>'is_admin' = 'true'
         OR raw_app_meta_data->>'is_admin' = 'true'
    )
  );

DROP POLICY IF EXISTS "Admins can read push logs" ON auto_push_log;
CREATE POLICY "Admins can read push logs" ON auto_push_log
  FOR SELECT USING (
    auth.uid() IN (
      SELECT id FROM auth.users
      WHERE raw_user_meta_data->>'is_admin' = 'true'
         OR raw_app_meta_data->>'is_admin' = 'true'
    )
  );

-- ============================================================
-- 5. SCHEDULE AUTO-PUSH EVERY 3 HOURS
--
-- Option A: pg_cron + pg_net (Supabase Pro/Team, or free tier with pg_net).
-- Replace <SUPABASE_PROJECT_REF> with your project reference (find it at
-- Dashboard > Project Settings > General > Reference, e.g. "abcdefghijklmn")
-- and <SERVICE_ROLE_KEY> with the service_role key (Project Settings > API).
--
-- Uses the service_role key as `apikey` so the edge function's internal-call
-- check passes. The function is deployed with --no-verify-jwt so pg_net's
-- request is accepted. Runs at HH:00, HH:20 and HH:40 of every 3rd hour.
-- ============================================================

SELECT cron.unschedule('auto-push-notifications') WHERE EXISTS (
  SELECT 1 FROM cron.job WHERE jobname = 'auto-push-notifications'
);

SELECT cron.schedule(
  'auto-push-notifications',
  '0 0,3,6,9,12,15,18,21 * * *',   -- every 3 hours at :00
  $$
  SELECT net.http_post(
    url := 'https://<SUPABASE_PROJECT_REF>.supabase.co/functions/v1/auto-push-notifications',
    headers := '{"Content-Type": "application/json", "apikey": "<SERVICE_ROLE_KEY>"}'::jsonb,
    body := '{}'::jsonb
  );
  $$
);

-- Check whether the cron job ran (and what it returned):
--   SELECT jobname, status, return_message, start_time
--   FROM cron.job_run_details
--   WHERE jobname = 'auto-push-notifications'
--   ORDER BY start_time DESC LIMIT 5;
--
-- If pg_net is not available, Option B below is the fallback.

-- ============================================================
-- Option B: External cron service (cron-job.org, GitHub Actions,
-- UptimeRobot, etc.) — works on any plan, no extensions needed.
-- Set it to run every 3 hours and POST to:
--
--   https://<SUPABASE_PROJECT_REF>.supabase.co/functions/v1/auto-push-notifications
--
-- Headers:
--   Content-Type: application/json
--   apikey: <SERVICE_ROLE_KEY>
--   Authorization: Bearer <SERVICE_ROLE_KEY>
-- Body: {}
-- ============================================================

-- 6. Seed with initial messages (Hinglish)
INSERT INTO notification_pool (title, body, active) VALUES
  ('Aaj nayi listings!', 'Aaj ke naye services aur businesses dekh lo OneDistrict par. 🚀', true),
  ('Apne area ki services dhundho', 'Plumber, electrician, caterer aur aur bhi bahut kuch apne paas milega.', true),
  ('Kuch dhund rahe ho?', 'Properties, vehicles, aur businesses OneDistrict par search karo.', true),
  ('Naye deals available', 'Apne paas ke featured listings aur special offers dekho.', true),
  ('Chuko mat!', 'Aaj ke top-rated businesses aur services browse karo.', true),
  ('Apna business list karo', 'OneDistrict join karo aur hazaaron local customers tak pahuncho.', true),
  ('Har roz nayi listings', 'Properties, vehicles aur services roz add hoti hain. Check karo!', true),
  ('Service chahiye?', 'Caterers se carpenters tak — apne sheher ke trusted professionals dhundho.', true),
  ('Apna sheher, apni listings', 'OneDistrict saare local services tumhari ungliyon par laata hai.', true),
  ('Student Zone jald aayega', 'Students ke liye naye resources aur opportunities aa rahe hain! 🎓', true)
ON CONFLICT DO NOTHING;

-- 7. Show messages view for admin
CREATE OR REPLACE VIEW notification_pool_stats AS
SELECT
  np.id,
  np.title,
  np.body,
  np.active,
  np.created_at,
  COUNT(apl.id) AS times_sent,
  COALESCE(SUM(apl.sent_count), 0) AS total_pushes
FROM notification_pool np
LEFT JOIN auto_push_log apl ON apl.pool_message_id = np.id
GROUP BY np.id
ORDER BY np.created_at DESC;