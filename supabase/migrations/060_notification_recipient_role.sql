-- ===========================================================================
-- 060_notification_recipient_role.sql
--
-- Tag notifications with the ROLE they are intended for so the consumer app
-- and the delivery-partner app can each show only their own.
--
-- Background: both apps share one auth user pool. An account can be a customer,
-- a store owner, an admin AND a registered delivery partner at the same time
-- (the admin test account currently is). The consumer app subscribes to the
-- `notifications` table and popped a snackbar for EVERY row it could read, so
-- delivery-partner notifications ("New delivery available nearby", partner
-- pre-accept pings, etc.) leaked into the consumer app.
--
-- New column `recipient_role` (default 'user') marks partner notifications:
--   * NEW_DELIVERY_OFFER        -> always 'partner'
--   * DELIVERY_ASSIGNED / ORDER_ACCEPTED / ORDER_REJECTED /
--     ORDER_DELIVERED / DELIVERY_FAILED
--                               -> 'partner' when the recipient is the order's
--                                  assigned partner and is NOT the customer or
--                                  the store owner
-- Everything else stays 'user' (customer / store owner / admin).
--
-- The consumer app ignores rows with recipient_role = 'partner'; those are
-- delivered to partners via FCM push + the delivery-partner app.
--
-- Idempotent + safe to re-run.
-- Apply: supabase db query --linked -f supabase/migrations/060_notification_recipient_role.sql
-- ===========================================================================

ALTER TABLE public.notifications
  ADD COLUMN IF NOT EXISTS recipient_role text NOT NULL DEFAULT 'user';

CREATE OR REPLACE FUNCTION public.notifications_set_recipient_role()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = '' AS $$
DECLARE
  v_customer uuid;
  v_store_owner uuid;
  v_assigned_partner uuid;
BEGIN
  -- Respect an explicitly provided value.
  IF NEW.recipient_role IS NOT NULL AND NEW.recipient_role <> 'user' THEN
    RETURN NEW;
  END IF;

  -- A new delivery offer is always a partner notification.
  IF NEW.notification_type = 'NEW_DELIVERY_OFFER' THEN
    NEW.recipient_role := 'partner';
    RETURN NEW;
  END IF;

  -- Delivery-job types: tag the assigned partner, unless the recipient is
  -- also the customer or the store owner of that order.
  IF NEW.notification_type IN (
        'DELIVERY_ASSIGNED', 'ORDER_ACCEPTED', 'ORDER_REJECTED',
        'ORDER_DELIVERED', 'DELIVERY_FAILED')
     AND NEW.order_id IS NOT NULL THEN
    SELECT o.customer_id, s.store_owner_id, dp.user_id
      INTO v_customer, v_store_owner, v_assigned_partner
    FROM public.grocery_orders o
    JOIN public.grocery_shops s ON s.id = o.store_id
    LEFT JOIN public.delivery_partners dp ON dp.id = o.delivery_partner_id
    WHERE o.id = NEW.order_id;

    IF v_assigned_partner IS NOT NULL
       AND NEW.recipient_user_id = v_assigned_partner
       AND NEW.recipient_user_id IS DISTINCT FROM v_customer
       AND NEW.recipient_user_id IS DISTINCT FROM v_store_owner THEN
      NEW.recipient_role := 'partner';
    END IF;
  END IF;

  RETURN NEW;
END $$;

DROP TRIGGER IF EXISTS trg_notifications_recipient_role ON public.notifications;
CREATE TRIGGER trg_notifications_recipient_role
  BEFORE INSERT ON public.notifications
  FOR EACH ROW EXECUTE FUNCTION public.notifications_set_recipient_role();

-- Backfill a best-effort role for recent existing rows.
UPDATE public.notifications n
   SET recipient_role = 'partner'
 WHERE n.recipient_role = 'user'
   AND n.notification_type = 'NEW_DELIVERY_OFFER';

DO $$ BEGIN
  RAISE NOTICE '060: notification recipient_role tagging ready.';
END $$;
