-- ============================================================
-- ACCEPT PROBE — critical test. Run in Supabase SQL Editor.
-- Ye advance_status ke core steps khud chalata hai (auth ke bina)
-- aur END me ROLLBACK karta hai. Koi data change NAHI hoga.
--
-- RESULT DEKHO:
--   "ALL_OK" = DB structure bilkul sahi hai; problem account/JWT/param side hai.
--   ERROR = asli bug yahi hai, woh full error paste karo.
-- ============================================================

DO $$
DECLARE
  v_oid bigint;
  v_uid uuid := '377963a8-981b-41b9-b37e-ab66e72717e7';
  v_to text := 'STORE_ACCEPTED';
BEGIN
  SELECT id INTO v_oid FROM grocery_orders
  WHERE status = 'PENDING_STORE_APPROVAL' ORDER BY id DESC LIMIT 1;

  RAISE NOTICE 'test order id = %', COALESCE(v_oid::text, '(none)');
  IF v_oid IS NULL THEN
    RAISE NOTICE 'NO PENDING ORDER — koi order nahi hai (lekin order 12 chahiye)';
    RETURN;
  END IF;

  -- step 1: record history (accept path)
  PERFORM grocery_record_history(v_oid, 'PENDING_STORE_APPROVAL', v_to, 'store',
                                 'Order accepted by store', v_uid);
  RAISE NOTICE 'step1 record_history OK';

  -- step 2: notify customer
  PERFORM grocery_notify('ORDER_ACCEPTED', v_uid, v_oid, 'Order accepted',
                         'Your grocery order #' || v_oid || ' has been accepted by the store.');
  RAISE NOTICE 'step2 notify OK';

  -- step 3: status update
  UPDATE grocery_orders SET status = v_to, updated_at = now() WHERE id = v_oid;
  RAISE NOTICE 'step3 update OK';

  -- success marker → forces ROLLBACK of the whole block (no data changed)
  RAISE EXCEPTION 'OBSERVED_SUCCESS_MARKER';

EXCEPTION WHEN OTHERS THEN
  IF SQLERRM = 'OBSERVED_SUCCESS_MARKER' THEN
    RAISE NOTICE 'ALL_OK';
  ELSIF SQLERRM LIKE '%22P02%' OR SQLERRM LIKE '%undefined%' OR SQLERRM LIKE '%does not exist%'
     OR SQLERRM LIKE '%permission denied%' THEN
    RAISE NOTICE 'DB_BROKEN_AT: %', SQLERRM;
  ELSE
    RAISE NOTICE 'UNEXPECTED: %', SQLERRM;
  END IF;
END $$;