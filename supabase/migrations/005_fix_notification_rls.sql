-- ============================================================
-- FIX: Run this after 004_auto_push_setup.sql
-- Fixes RLS so the admin can actually use the tables.
-- ============================================================

-- Drop the restrictive policies
DROP POLICY IF EXISTS "Admins can manage notification pool" ON notification_pool;
DROP POLICY IF EXISTS "Admins can read push logs" ON auto_push_log;

-- Allow anyone to read active pool messages (needed by Edge Function)
CREATE POLICY "Anyone can read active pool" ON notification_pool
  FOR SELECT USING (active = true);

-- Allow authenticated users to read all pool messages
CREATE POLICY "Auth users read pool" ON notification_pool
  FOR SELECT USING (auth.role() = 'authenticated');

-- Allow authenticated users full access to the pool (admin is the only
-- user who can sign in via the app, so this is safe)
CREATE POLICY "Auth users manage pool" ON notification_pool
  FOR ALL USING (auth.role() = 'authenticated');

-- Allow authenticated users to read push logs
CREATE POLICY "Auth users read logs" ON auto_push_log
  FOR SELECT USING (auth.role() = 'authenticated');

-- Allow Edge Functions (service role) to insert logs
CREATE POLICY "Service role insert logs" ON auto_push_log
  FOR INSERT WITH CHECK (true);

-- Also allow Edge Functions to read pool for auto-push
CREATE POLICY "Service role read pool" ON notification_pool
  FOR SELECT USING (true);
