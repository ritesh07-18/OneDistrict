-- ============================================================
-- GROCERY DIAGNOSTIC v2 — SELECT-only, ek bhi fail ho to baki chalenge.
-- Supabase SQL Editor me run karo, phir poora RESULT paste karo.
-- Safe (read-only).
-- ============================================================

-- 1) Realtime me notifications hai? (snackbar/realtime fix applied?)
SELECT tablename FROM pg_publication_tables
WHERE pubname = 'supabase_realtime' AND schemaname = 'public'
ORDER BY tablename;

-- 2) pg_net installed? (FCM push prerequisite)
SELECT extname FROM pg_extension WHERE extname = 'pg_net';

-- 3) grocery_advance_status ka current source (kaunsa version installed)
SELECT CASE
  WHEN to_regprocedure('public.grocery_advance_status(bigint,text,text,text,text)') IS NULL
    THEN '5-ARG FUNCTION NOT FOUND'
  ELSE pg_get_functiondef('public.grocery_advance_status(bigint,text,text,text,text)'::regprocedure)
END AS advance_status_def;

-- 4) Recent push activity (empty = kabhi push attempt nahi hua)
SELECT CASE WHEN to_regclass('public.grocery_push_log') IS NULL
  THEN 'grocery_push_log TABLE MISSING (fix_all not run)'
  ELSE (
    SELECT COALESCE(string_agg(row_txt, E'\n'), '(empty)')
    FROM (
      SELECT id::text || ' | ' || coalesce(order_id::text,'-') || ' | ' ||
             coalesce(action,'') || ' | ' || coalesce(result,'') || ' | ' ||
             coalesce(error,'') AS row_txt
      FROM grocery_push_log ORDER BY id DESC LIMIT 10
    ) t
  )
END AS push_log;

-- 5) Recent orders: status + customer + store
SELECT id, store_id, customer_id, status, created_at
FROM grocery_orders ORDER BY id DESC LIMIT 8;

-- 6) Store -> owner mapping (accept kis account se hoga)
SELECT s.id, s.name, s.store_owner_id,
       u.email AS owner_email,
       s.operating_status, s.opening_hours, s.closing_hours
FROM grocery_shops s
LEFT JOIN auth.users u ON u.id = s.store_owner_id
ORDER BY s.id;

-- 7) Admin email ka user id
SELECT id, email FROM auth.users WHERE email = '7398500509@onedistrict.app';

-- 9) notifications table ke RLS policies (kya realtime snackbar broadcast hoga)
SELECT policyname, cmd, qual AS using_clause
FROM pg_policies WHERE tablename = 'notifications';

-- 10) grocery_orders ke policies (store owner ko read milta hai?)
SELECT policyname, cmd, qual AS using_clause
FROM pg_policies WHERE tablename = 'grocery_orders';

-- Newest pending order (accept ka candidate) + advance_status signatures
SELECT id AS order_id, status FROM grocery_orders
WHERE status = 'PENDING_STORE_APPROVAL' ORDER BY id DESC LIMIT 1;

SELECT proname, pg_get_function_identity_arguments(oid) AS args
FROM pg_proc WHERE proname = 'grocery_advance_status' ORDER BY oid;