-- ============================================================
-- Stop the blind broadcast push
-- ============================================================
-- 004_auto_push_setup.sql registered a pg_cron job that fired
-- `auto-push-notifications` every 3 hours and pushed ONE RANDOM message from
-- `notification_pool` to EVERY registered device in the district. Nobody
-- opted in to that cadence and the copy said nothing about the receiver.
--
-- v1.0.6 retires it:
--   1. the cron job is unscheduled, so nothing fires automatically any more;
--   2. every pooled message is deactivated, so even a manual invocation of the
--      edge function has nothing to pick and returns early;
--   3. the tables, policies and the edge function itself are left in place —
--      a manual, admin-only broadcast from NotificationCenterScreen (which
--      posts explicit title/body via `send-notification`) still works, and so
--      do the transactional pushes: order status, ticket confirmation, listing
--      approval and expiry reminders.
--
-- Personalised, Hinglish notifications now live in the client
-- (`lib/core/services/auto_notification_service.dart`): at most one per day,
-- only for a signed-in user with a name, and only when it has something
-- specific to say about that user.
--
-- Safe to re-run.
-- ============================================================

-- 1. Stop the schedule.
DO $$
DECLARE
  v_jobid BIGINT;
BEGIN
  IF to_regnamespace('cron') IS NULL THEN
    RAISE NOTICE 'pg_cron not installed — nothing to unschedule.';
    RETURN;
  END IF;
  FOR v_jobid IN
    SELECT jobid FROM cron.job WHERE jobname = 'auto-push-notifications'
  LOOP
    PERFORM cron.unschedule(v_jobid);
  END LOOP;
END $$;

-- 2. Deactivate the pool so a stale cron row (or a leftover external cron
--    service such as cron-job.org / GitHub Actions) cannot send anything.
UPDATE public.notification_pool SET active = false WHERE active = true;

-- 3. Confirm the job is gone (returns 0 rows when clean).
--    SELECT jobname, schedule FROM cron.job
--     WHERE jobname = 'auto-push-notifications';