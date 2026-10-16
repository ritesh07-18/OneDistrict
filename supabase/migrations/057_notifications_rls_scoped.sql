-- ============================================================
-- 057 — Scope `notifications` reads to the recipient
--
-- The original policy ("Anyone can read notifications", USING true) let every
-- client SELECT — and, because the table is in `supabase_realtime`, RECEIVE
-- over realtime — every other user's notifications (including order updates).
--
-- New rule:
--   * a user may read rows addressed to them (recipient_user_id = auth.uid()), and
--   * global broadcasts (recipient_user_id IS NULL) that admins send.
--
-- This makes the existing realtime notification channel private per user, which
-- the web Notification-API bridge relies on.
--
-- Idempotent + safe to re-run.
-- Apply: supabase db query --linked -f supabase/migrations/057_notifications_rls_scoped.sql
-- ============================================================

DROP POLICY IF EXISTS "Anyone can read notifications" ON public.notifications;
DROP POLICY IF EXISTS "Users read own or broadcast notifications" ON public.notifications;

CREATE POLICY "Users read own or broadcast notifications" ON public.notifications
  FOR SELECT TO authenticated
  USING (
    recipient_user_id IS NULL
    OR recipient_user_id = auth.uid()
  );

CREATE INDEX IF NOT EXISTS idx_notifications_recipient_created
  ON public.notifications (recipient_user_id, created_at DESC);
