-- ============================================================
-- Server-Side Auto Push Notifications Setup
-- Run this in Supabase SQL Editor to enable auto-push.
-- ============================================================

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

-- 3. Enable pg_cron and pg_net extensions (Supabase free tier)
-- Run these separately if they fail:
-- CREATE EXTENSION IF NOT EXISTS pg_cron;
-- CREATE EXTENSION IF NOT EXISTS pg_net;

-- 4. Schedule the auto-push Edge Function to run every 4 hours
-- Replace <SUPABASE_PROJECT_REF> with your project reference
-- and <FUNCTION_SECRET> with a strong random string.

-- Option A: Using pg_cron + pg_net (if extensions are enabled):
-- SELECT cron.schedule(
--   'auto-push-notifications',
--   '0 */4 * * *',  -- every 4 hours at :00
--   $$
--   SELECT net.http_post(
--     url := 'https://<SUPABASE_PROJECT_REF>.supabase.co/functions/v1/auto-push-notifications',
--     headers := '{"Content-Type": "application/json", "apikey": "<SUPABASE_ANON_KEY>"}'::jsonb,
--     body := '{}'::jsonb
--   );
--   $$
-- );

-- Option B: External cron service (cron-job.org, GitHub Actions, etc.)
-- POST to: https://<SUPABASE_PROJECT_REF>.supabase.co/functions/v1/auto-push-notifications
-- Headers:
--   Content-Type: application/json
--   apikey: <SUPABASE_SERVICE_ROLE_KEY>
--   Authorization: Bearer <SUPABASE_SERVICE_ROLE_KEY>
-- Body: {}

-- 5. RLS: only admins can manage the pool
ALTER TABLE notification_pool ENABLE ROW LEVEL SECURITY;
ALTER TABLE auto_push_log ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Admins can manage notification pool" ON notification_pool
  FOR ALL USING (
    auth.uid() IN (
      SELECT id FROM auth.users
      WHERE raw_user_meta_data->>'is_admin' = 'true'
         OR raw_app_meta_data->>'is_admin' = 'true'
    )
  );

CREATE POLICY "Admins can read push logs" ON auto_push_log
  FOR SELECT USING (
    auth.uid() IN (
      SELECT id FROM auth.users
      WHERE raw_user_meta_data->>'is_admin' = 'true'
         OR raw_app_meta_data->>'is_admin' = 'true'
    )
  );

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
