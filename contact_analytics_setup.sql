-- ============================================================
-- CONTACT EVENTS (CALL / WHATSAPP ANALYTICS) SETUP
-- Run this entire file in your Supabase SQL Editor (Dashboard > SQL Editor).
-- Safe to re-run (CREATE TABLE IF NOT EXISTS / DROP POLICY IF EXISTS).
--
-- Fixes the blank Call/WhatsApp analytics screen: the app references the
-- `contact_events` table but it was never created, so logging silently failed
-- and the analytics screen had nothing to show.
-- ============================================================

-- 1. TABLE
-- ============================================================

CREATE TABLE IF NOT EXISTS contact_events (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  listing_id BIGINT NOT NULL,
  listing_title TEXT DEFAULT '',
  listing_type TEXT DEFAULT '',
  event_type TEXT NOT NULL CHECK (event_type IN ('call', 'whatsapp')),
  created_at TIMESTAMPTZ DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_contact_events_listing ON contact_events(listing_id);
CREATE INDEX IF NOT EXISTS idx_contact_events_type ON contact_events(event_type);

-- 2. ROW LEVEL SECURITY
-- ============================================================

ALTER TABLE contact_events ENABLE ROW LEVEL SECURITY;

-- Anyone (logged-in or not) browsing a listing can log a call/whatsapp event.
DROP POLICY IF EXISTS "Anyone can log contact events" ON contact_events;
CREATE POLICY "Anyone can log contact events" ON contact_events
  FOR INSERT WITH CHECK (
    auth.role() IN ('anon', 'authenticated')
  );

-- Only admins can view the analytics
-- (matches the existing is_admin pattern used across the project).
DROP POLICY IF EXISTS "Admins can read contact events" ON contact_events;
CREATE POLICY "Admins can read contact events" ON contact_events
  FOR SELECT USING (
    auth.role() = 'authenticated'
    AND (
      auth.jwt() ->> 'is_admin' = 'true'
      OR auth.jwt() -> 'user_metadata' ->> 'is_admin' = 'true'
      OR auth.jwt() ->> 'email' = '7398500509@onedistrict.app'
    )
  );