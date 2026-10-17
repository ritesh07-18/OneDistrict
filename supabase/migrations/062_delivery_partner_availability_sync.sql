-- ===========================================================================
-- 062_delivery_partner_availability_sync.sql
--
-- BUG: a delivery partner could get permanently stuck in `availability='busy'`
-- with no active order. Example observed in production:
--
--   * partner claims order  -> delivery_partners.availability = 'busy'
--   * the order is then deleted / cancelled / rejected / reassigned so that
--     it is no longer assigned to that partner — but nothing resets the flag.
--
-- Consequences: the partner app treats `busy` as "not online", so the
-- available-jobs pool stops refreshing (new orders never show) and the
-- availability toggle is disabled — the partner is blocked with no way out.
--
-- `delivery_complete` / `delivery_fail` / `delivery_reject_offer` already reset
-- the flag, but order deletion, customer cancellation and other paths did not.
--
-- Fix:
--   1. A trigger on grocery_orders that releases a partner whenever they no
--      longer have any order in the active set (covers update, delete,
--      reassignment and every status transition).
--   2. Repair any partner currently stuck busy with no active order.
--
-- Idempotent + safe to re-run.
-- Apply: supabase db query --linked -f supabase/migrations/062_delivery_partner_availability_sync.sql
-- ===========================================================================

-- ---------------------------------------------------------------------------
-- 1. Release a partner once they have no active order left.
--    Active states = every status where an order is still "with" the partner.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.delivery_sync_partner_availability()
RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $fn$
DECLARE
  v_active_states text[] := ARRAY[
    'PENDING_STORE_APPROVAL', 'STORE_ACCEPTED', 'PREPARING',
    'PACKED', 'DELIVERY_CONFIRMED', 'OUT_FOR_DELIVERY'];
  v_partner bigint;
  v_still_active boolean;
BEGIN
  IF TG_OP = 'DELETE' THEN
    v_partner := OLD.delivery_partner_id;
    IF v_partner IS NULL THEN RETURN OLD; END IF;
    SELECT EXISTS (
      SELECT 1 FROM public.grocery_orders
      WHERE delivery_partner_id = v_partner
        AND status = ANY(v_active_states)
    ) INTO v_still_active;
  ELSE
    v_partner := OLD.delivery_partner_id;
    IF v_partner IS NULL THEN RETURN NEW; END IF;
    -- Still the same partner on an active order: nothing to release.
    IF v_partner = NEW.delivery_partner_id AND NEW.status = ANY(v_active_states) THEN
      RETURN NEW;
    END IF;
    SELECT EXISTS (
      SELECT 1 FROM public.grocery_orders
      WHERE delivery_partner_id = v_partner
        AND id <> NEW.id
        AND status = ANY(v_active_states)
    ) INTO v_still_active;
  END IF;

  IF NOT v_still_active THEN
    UPDATE public.delivery_partners
      SET availability = 'online', updated_at = now()
      WHERE id = v_partner AND availability = 'busy';
  END IF;

  RETURN COALESCE(NEW, OLD);
END $fn$;

DROP TRIGGER IF EXISTS trg_delivery_sync_partner_availability ON public.grocery_orders;
CREATE TRIGGER trg_delivery_sync_partner_availability
AFTER UPDATE OR DELETE ON public.grocery_orders
FOR EACH ROW EXECUTE FUNCTION public.delivery_sync_partner_availability();

-- ---------------------------------------------------------------------------
-- 2. Repair partners stuck `busy` with no active order.
-- ---------------------------------------------------------------------------
UPDATE public.delivery_partners p
  SET availability = 'online', updated_at = now()
  WHERE p.availability = 'busy'
    AND NOT EXISTS (
      SELECT 1 FROM public.grocery_orders o
      WHERE o.delivery_partner_id = p.id
        AND o.status IN ('PENDING_STORE_APPROVAL', 'STORE_ACCEPTED', 'PREPARING',
                         'PACKED', 'DELIVERY_CONFIRMED', 'OUT_FOR_DELIVERY')
    );

DO $$ BEGIN
  RAISE NOTICE '062: delivery partner availability sync ready.';
END $$;
