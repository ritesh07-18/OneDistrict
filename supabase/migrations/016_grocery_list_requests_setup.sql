-- ============================================================
-- SHOPPING LIST REQUESTS (customer uploads a list image)
-- Run in Supabase SQL Editor. Safe to re-run.
--
-- A customer opens a store and uploads a photo of their shopping
-- list (handwritten / typed). The store owner and admin both see
-- the list, open the image, and reply with feedback on which items
-- are NOT available. The customer sees the status + feedback.
-- ============================================================

CREATE TABLE IF NOT EXISTS grocery_list_requests (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  store_id BIGINT NOT NULL REFERENCES grocery_shops(id) ON DELETE CASCADE,
  user_id UUID REFERENCES auth.users(id) ON DELETE SET NULL,
  customer_name TEXT DEFAULT '',
  customer_phone TEXT DEFAULT '',
  image_url TEXT NOT NULL,
  note TEXT DEFAULT '',
  status TEXT DEFAULT 'pending',                 -- pending | reviewed | fulfilled | cancelled
  feedback TEXT DEFAULT '',                      -- owner/admin reply (unavailable items etc.)
  created_at TIMESTAMPTZ DEFAULT now(),
  updated_at TIMESTAMPTZ DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_grocery_list_requests_store ON grocery_list_requests(store_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_grocery_list_requests_user ON grocery_list_requests(user_id, created_at DESC);

ALTER TABLE grocery_list_requests ENABLE ROW LEVEL SECURITY;

-- Customer: read their own lists (+ status & feedback), create new ones.
DROP POLICY IF EXISTS "Customers read own list requests" ON grocery_list_requests;
CREATE POLICY "Customers read own list requests" ON grocery_list_requests
  FOR SELECT USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "Customers create list requests" ON grocery_list_requests;
CREATE POLICY "Customers create list requests" ON grocery_list_requests
  FOR INSERT WITH CHECK (
    auth.role() = 'authenticated' AND auth.uid() = user_id
  );

-- Staff (store owner / admins): read + update lists for their store.
DROP POLICY IF EXISTS "Staff read store list requests" ON grocery_list_requests;
CREATE POLICY "Staff read store list requests" ON grocery_list_requests
  FOR SELECT USING (
    auth.role() = 'authenticated' AND (
      auth.jwt() ->> 'is_admin' = 'true'
      OR auth.jwt() ->> 'email' = '7398500509@onedistrict.app'
      OR auth.uid() IN (SELECT store_owner_id FROM grocery_shops WHERE id = store_id)
    )
  );

DROP POLICY IF EXISTS "Staff update store list requests" ON grocery_list_requests;
CREATE POLICY "Staff update store list requests" ON grocery_list_requests
  FOR UPDATE USING (
    auth.role() = 'authenticated' AND (
      auth.jwt() ->> 'is_admin' = 'true'
      OR auth.jwt() ->> 'email' = '7398500509@onedistrict.app'
      OR auth.uid() IN (SELECT store_owner_id FROM grocery_shops WHERE id = store_id)
    )
  );

-- ════════════════════════════════════════════════════════════
-- NOTIFICATIONS (reuses grocery_notify helper)
--   * customer uploads list  -> notify store owner + admin
--   * staff replies feedback  -> notify the customer
-- ════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION fn_list_request_notify()
RETURNS TRIGGER LANGUAGE plpgsql SECURITY DEFINER AS $$
DECLARE
  v_owner UUID;
  v_admin UUID;
  v_store TEXT;
BEGIN
  IF TG_OP = 'INSERT' THEN
    SELECT store_owner_id, name INTO v_owner, v_store
      FROM grocery_shops WHERE id = NEW.store_id;
    SELECT id INTO v_admin FROM auth.users WHERE email = '7398500509@onedistrict.app';
    IF v_owner IS NOT NULL THEN
      PERFORM grocery_notify('NEW_LIST',
        v_owner, NULL,
        'New shopping list',
        'A customer sent a shopping list to ' || v_store || '.');
    END IF;
    IF v_admin IS NOT NULL THEN
      PERFORM grocery_notify('NEW_LIST',
        v_admin, NULL,
        'New shopping list',
        'A customer sent a shopping list to ' || v_store || '.');
    END IF;
  ELSIF TG_OP = 'UPDATE' THEN
    IF NEW.status <> OLD.status OR NEW.feedback <> OLD.feedback THEN
      IF NEW.user_id IS NOT NULL THEN
        PERFORM grocery_notify('LIST_FEEDBACK',
          NEW.user_id, NULL,
          'Shopping list update',
          CASE
            WHEN NEW.feedback <> '' THEN 'Store replied: ' || NEW.feedback
            ELSE 'Your shopping list status is now: ' || NEW.status
          END);
      END IF;
    END IF;
  END IF;
  RETURN NEW;
END $$;

DROP TRIGGER IF EXISTS trg_list_request_notify ON grocery_list_requests;
CREATE TRIGGER trg_list_request_notify
  AFTER INSERT OR UPDATE OF status, feedback ON grocery_list_requests
  FOR EACH ROW EXECUTE FUNCTION fn_list_request_notify();