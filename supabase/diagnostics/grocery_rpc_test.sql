-- ============================================================
-- RPC TEST — bilkul app jaisa authenticated call + rollback (koi change nahi)
-- Run as ONE batch. Result paste karo.
-- ============================================================

-- A) KYA function exist karta hai (correct schema ke saath)
SELECT n.nspname AS schema, p.proname, p.proargnames AS args
FROM pg_proc p
JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname = 'public'
  AND p.proname IN ('grocery_advance_status','grocery_advance_status_core','grocery_record_history')
ORDER BY p.proname;

-- B) App JITNA HAI WAISA authenticated call (user 377963 = admin/store owner)
BEGIN;
SET LOCAL ROLE authenticated;
SET LOCAL request.jwt.claims =
  '{"sub":"377963a8-981b-41b9-b37e-ab66e72717e7","email":"7398500509@onedistrict.app","role":"authenticated","is_admin":"true"}';

SELECT grocery_advance_status(
  (SELECT id FROM grocery_orders WHERE status='PENDING_STORE_APPROVAL' ORDER BY id DESC LIMIT 1),
  'accept'
) AS accept_result;

ROLLBACK;