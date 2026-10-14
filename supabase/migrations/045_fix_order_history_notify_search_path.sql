-- ============================================================
-- FIX: order placement blew up in the notification/history chain with
--   ERROR 42P01: relation "grocery_order_status_history" does not exist
--
-- Root cause: grocery_place_order runs SECURITY DEFINER with
--   SET search_path = ''  (correct hardening). It calls three helper
--   functions that were created WITHOUT a pinned search_path and that
--   reference tables/functions UNQUALIFIED:
--     grocery_record_history -> grocery_order_status_history
--     grocery_notify         -> notifications, grocery_push_log, grocery_push()
--     grocery_push           -> grocery_push_log, grocery_config
--   The empty search_path propagates to these callees, so their unqualified
--   names fail to resolve. Previously masked because online ordering was off.
--
-- Fix: re-create all three with SET search_path = '' and fully-qualified
--   public.* references (and public.grocery_push()). Behaviour is unchanged.
--
-- Apply: supabase db query --linked -f supabase/migrations/045_fix_order_history_notify_search_path.sql
-- ============================================================

CREATE OR REPLACE FUNCTION public.grocery_record_history(
  p_order_id bigint,
  p_from text,
  p_to text,
  p_role text,
  p_note text,
  p_changed_by uuid
) RETURNS void
LANGUAGE plpgsql SET search_path = '' AS $fn$
BEGIN
  INSERT INTO public.grocery_order_status_history
    (order_id, from_status, to_status, changed_by, changed_by_role, note)
  VALUES
    (p_order_id, p_from, p_to, p_changed_by, p_role, p_note);
END $fn$;

CREATE OR REPLACE FUNCTION public.grocery_notify(
  p_type text,
  p_recipient uuid,
  p_order_id bigint,
  p_title text,
  p_body text
) RETURNS void
LANGUAGE plpgsql SET search_path = '' AS $fn$
BEGIN
  IF p_recipient IS NULL THEN RETURN; END IF;

  BEGIN
    INSERT INTO public.notifications (title, body, notification_type, recipient_user_id, order_id)
    VALUES (p_title, p_body, p_type, p_recipient, p_order_id);
  EXCEPTION WHEN OTHERS THEN
    INSERT INTO public.grocery_push_log (recipient, order_id, action, result, error)
    VALUES (p_recipient, p_order_id, 'notify_insert:' || p_type, 'error', SQLERRM);
  END;

  PERFORM public.grocery_push(p_recipient, p_order_id, p_title, p_body, p_type);
END $fn$;

CREATE OR REPLACE FUNCTION public.grocery_push(
  p_recipient uuid,
  p_order_id bigint,
  p_title text,
  p_body text,
  p_type text
) RETURNS void
LANGUAGE plpgsql SET search_path = '' AS $fn$
DECLARE
  v_url TEXT;
  v_has_pg_net BOOLEAN;
BEGIN
  IF p_recipient IS NULL THEN RETURN; END IF;

  -- pg_net present if ANY net.http_post exists (don't hard-code the signature).
  SELECT EXISTS (
    SELECT 1 FROM pg_proc p
    JOIN pg_namespace n ON n.oid = p.pronamespace
    WHERE n.nspname = 'net' AND p.proname = 'http_post'
  ) INTO v_has_pg_net;
  IF NOT v_has_pg_net THEN
    INSERT INTO public.grocery_push_log (recipient, order_id, action, result, error)
    VALUES (p_recipient, p_order_id, p_type, 'skipped', 'pg_net not installed');
    RETURN;
  END IF;

  SELECT COALESCE((SELECT value FROM public.grocery_config WHERE key = 'push_function_url'), '')
  INTO v_url;
  IF v_url = '' THEN
    INSERT INTO public.grocery_push_log (recipient, order_id, action, result, error)
    VALUES (p_recipient, p_order_id, p_type, 'skipped', 'push_function_url empty');
    RETURN;
  END IF;

  BEGIN
    PERFORM net.http_post(
      url := v_url,
      headers := jsonb_build_object('Content-Type', 'application/json'),
      body := jsonb_build_object(
        'user_id', p_recipient::text,
        'title', p_title,
        'body', p_body,
        'data', jsonb_build_object('order_id', p_order_id, 'type', p_type)
      )
    );
  EXCEPTION WHEN OTHERS THEN
    INSERT INTO public.grocery_push_log (recipient, order_id, action, result, error)
    VALUES (p_recipient, p_order_id, p_type, 'error', SQLERRM);
  END;
END $fn$;
