-- ============================================================
-- SUGGESTION CENTER SETUP
-- Run this entire file in your Supabase SQL Editor (Dashboard > SQL Editor).
-- Safe to re-run (CREATE TABLE IF NOT EXISTS / CREATE OR REPLACE VIEW).
--
-- Lets users suggest features/services they want on OneDistrict and vote on
-- each other's ideas. Votes are counted from a separate table so nobody can
-- fake the vote numbers.
-- ============================================================

-- 1. SUGGESTIONS TABLE (one row per idea)
CREATE TABLE IF NOT EXISTS suggestions (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  title TEXT NOT NULL,
  description TEXT DEFAULT '',
  user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
  user_name TEXT DEFAULT '',
  created_at TIMESTAMPTZ DEFAULT now()
);

ALTER TABLE suggestions ENABLE ROW LEVEL SECURITY;

-- Suggestions are public: the whole leaderboard is visible to everyone.
DROP POLICY IF EXISTS "Anyone can view suggestions" ON suggestions;
CREATE POLICY "Anyone can view suggestions" ON suggestions
  FOR SELECT USING (true);

-- A signed-in user can suggest an idea (only their own row).
DROP POLICY IF EXISTS "Users can add suggestions" ON suggestions;
CREATE POLICY "Users can add suggestions" ON suggestions
  FOR INSERT WITH CHECK (auth.role() = 'authenticated' AND auth.uid() = user_id);

-- The author can edit / delete their own suggestion.
DROP POLICY IF EXISTS "Owners can update own suggestions" ON suggestions;
CREATE POLICY "Owners can update own suggestions" ON suggestions
  FOR UPDATE USING (auth.uid() = user_id)
  WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "Owners can delete own suggestions" ON suggestions;
CREATE POLICY "Owners can delete own suggestions" ON suggestions
  FOR DELETE USING (auth.uid() = user_id);

-- The admin can delete ANY suggestion.
DROP POLICY IF EXISTS "Admins can delete any suggestion" ON suggestions;
CREATE POLICY "Admins can delete any suggestion" ON suggestions
  FOR DELETE USING (
    auth.role() = 'authenticated'
    AND (
      auth.jwt() ->> 'is_admin' = 'true'
      OR auth.jwt() ->> 'email' = '7398500509@onedistrict.app'
    )
  );

-- 2. VOTES TABLE (one row per user per suggestion = 1 vote, no double-voting)
CREATE TABLE IF NOT EXISTS suggestion_votes (
  suggestion_id BIGINT REFERENCES suggestions(id) ON DELETE CASCADE,
  user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
  created_at TIMESTAMPTZ DEFAULT now(),
  PRIMARY KEY (suggestion_id, user_id)
);

ALTER TABLE suggestion_votes ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Anyone can view votes" ON suggestion_votes;
CREATE POLICY "Anyone can view votes" ON suggestion_votes
  FOR SELECT USING (true);

DROP POLICY IF EXISTS "Users can vote on suggestions" ON suggestion_votes;
CREATE POLICY "Users can vote on suggestions" ON suggestion_votes
  FOR INSERT WITH CHECK (auth.role() = 'authenticated' AND auth.uid() = user_id);

-- Users can remove their own vote.
DROP POLICY IF EXISTS "Users can unvote" ON suggestion_votes;
CREATE POLICY "Users can unvote" ON suggestion_votes
  FOR DELETE USING (auth.uid() = user_id);

-- 3. LEADERBOARD VIEW (vote count is always real, never faked)
-- The app reads v_suggestions and sorts by votes. The votes number is counted
-- live from suggestion_votes, so a user can never insert a fake vote count.
CREATE OR REPLACE VIEW v_suggestions AS
SELECT
  s.id,
  s.title,
  s.description,
  s.user_id,
  s.user_name,
  s.created_at,
  COALESCE(v.cnt, 0)::int AS votes
FROM suggestions s
LEFT JOIN (
  SELECT suggestion_id, count(*) AS cnt
  FROM suggestion_votes
  GROUP BY suggestion_id
) v ON v.suggestion_id = s.id;

-- Apply RLS of the underlying tables when the view is read.
ALTER VIEW v_suggestions SET (security_invoker = on);

-- Make the view readable by the app's anon/authenticated roles.
GRANT SELECT ON v_suggestions TO anon, authenticated;