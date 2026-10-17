-- ===========================================================================
-- 065_grocery_settlement_admin.sql
--
-- TRANSACTIONS & SETTLEMENT — admin reporting, store payout lifecycle, COD
-- toggle and the small client-facing checkout config.
--
--   * grocery_checkout_config()            (client) which payment methods exist
--   * admin_settlement_settings()          config read
--   * admin_settlement_summary()           company P&L for a window
--   * admin_settlement_by_store()          per-store breakdown
--   * admin_settlement_by_partner()        per-partner breakdown
--   * admin_settlement_orders()            order-level ledger
--   * admin_run_store_payouts()            create weekly store payouts
--   * admin_list_store_payouts()           list
--   * admin_approve_store_payout()         pending -> approved
--   * admin_mark_store_payout_paid()       approved -> paid
--   * admin_cancel_store_payout()          release entries + cancel
--   * admin_set_cod_enabled()              COD on/off
--   * admin_update_settlement_config()     gateway fee pct / bearer
--   * admin_settlement_refresh_all()       re-run the per-order snapshot
--
-- Apply: supabase db query --linked -f supabase/migrations/065_grocery_settlement_admin.sql
-- ===========================================================================

-- ---------------------------------------------------------------------------
-- 1. Client-facing checkout config
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.grocery_checkout_config()
RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
  SELECT jsonb_build_object(
    'cod_enabled', COALESCE((SELECT (value)::boolean FROM public.grocery_config WHERE key = 'cod_enabled'), true),
    'special_discount_enabled', true,
    'gateway_fee_pct', COALESCE((SELECT value::numeric FROM public.grocery_config WHERE key = 'gateway_fee_pct'), 0)
  );
$$;

GRANT EXECUTE ON FUNCTION public.grocery_checkout_config() TO anon, authenticated;

-- ---------------------------------------------------------------------------
-- 2. Admin config read / write
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.admin_settlement_settings()
RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
  SELECT CASE WHEN public.is_admin() THEN jsonb_build_object(
    'gateway_fee_pct', COALESCE((SELECT value::numeric FROM public.grocery_config WHERE key = 'gateway_fee_pct'), 0),
    'gateway_fee_bearer', COALESCE((SELECT value FROM public.grocery_config WHERE key = 'gateway_fee_bearer'), 'company'),
    'store_commission_pct', COALESCE((SELECT value::numeric FROM public.grocery_config WHERE key = 'store_commission_pct'), 0),
    'cod_enabled', COALESCE((SELECT (value)::boolean FROM public.grocery_config WHERE key = 'cod_enabled'), true)
  ) ELSE '{}'::jsonb END;
$$;

REVOKE ALL ON FUNCTION public.admin_settlement_settings() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_settlement_settings() TO authenticated, service_role;

CREATE OR REPLACE FUNCTION public.admin_update_settlement_config(
  p_gateway_fee_pct numeric DEFAULT NULL,
  p_gateway_fee_bearer text DEFAULT NULL
) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
BEGIN
  IF NOT public.is_admin() THEN RAISE EXCEPTION 'UNAUTHORIZED'; END IF;
  IF p_gateway_fee_bearer IS NOT NULL AND p_gateway_fee_bearer NOT IN ('company','store','partner') THEN
    RAISE EXCEPTION 'INVALID_BEARER';
  END IF;
  IF p_gateway_fee_pct IS NOT NULL THEN
    INSERT INTO public.grocery_config (key, value) VALUES ('gateway_fee_pct', p_gateway_fee_pct::text)
      ON CONFLICT (key) DO UPDATE SET value = EXCLUDED.value;
  END IF;
  IF p_gateway_fee_bearer IS NOT NULL THEN
    INSERT INTO public.grocery_config (key, value) VALUES ('gateway_fee_bearer', p_gateway_fee_bearer)
      ON CONFLICT (key) DO UPDATE SET value = EXCLUDED.value;
  END IF;
  RETURN public.admin_settlement_settings();
END $$;

REVOKE ALL ON FUNCTION public.admin_update_settlement_config(numeric, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_update_settlement_config(numeric, text) TO authenticated, service_role;

CREATE OR REPLACE FUNCTION public.admin_set_cod_enabled(p_enabled boolean)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
BEGIN
  IF NOT public.is_admin() THEN RAISE EXCEPTION 'UNAUTHORIZED'; END IF;
  INSERT INTO public.grocery_config (key, value, description)
  VALUES ('cod_enabled', CASE WHEN p_enabled THEN 'true' ELSE 'false' END,
          'Allow Cash-on-Delivery at checkout (admin toggle)')
  ON CONFLICT (key) DO UPDATE SET value = EXCLUDED.value;
  RETURN jsonb_build_object('cod_enabled', p_enabled);
END $$;

REVOKE ALL ON FUNCTION public.admin_set_cod_enabled(boolean) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_set_cod_enabled(boolean) TO authenticated, service_role;

-- ---------------------------------------------------------------------------
-- 3. Reporting
-- ---------------------------------------------------------------------------

-- Shared window + status filter helper (inline in each function).
CREATE OR REPLACE FUNCTION public.admin_settlement_summary(
  p_from timestamptz DEFAULT NULL,
  p_to   timestamptz DEFAULT NULL
) RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
  WITH win AS (
    SELECT COALESCE(p_from, now() - interval '30 days') AS f,
           COALESCE(p_to, now()) AS t
  ),
  rows AS (
    SELECT e.*
      FROM public.grocery_settlement_entries e CROSS JOIN win
     WHERE public.is_admin()
       AND e.created_at >= win.f AND e.created_at < win.t
       AND e.order_status NOT IN ('CUSTOMER_CANCELLED', 'STORE_REJECTED', 'AWAITING_PAYMENT')
  )
  SELECT jsonb_build_object(
    'orders', count(*),
    'customer_revenue', COALESCE(round(sum(customer_total), 2), 0),
    'goods_collected', COALESCE(round(sum(product_collected), 2), 0),
    'delivery_collected', COALESCE(round(sum(delivery_collected), 2), 0),
    'store_share', COALESCE(round(sum(store_goods_share), 2), 0),
    'partner_share', COALESCE(round(sum(partner_payout), 2), 0),
    'company_goods_share', COALESCE(round(sum(company_goods_share), 2), 0),
    'company_delivery_share', COALESCE(round(sum(company_delivery_share), 2), 0),
    'gateway_fees', COALESCE(round(sum(gateway_fee), 2), 0),
    'company_net', COALESCE(round(sum(company_net), 2), 0),
    'special_discount_orders', count(*) FILTER (WHERE special_discount_applied)
  )
  FROM rows;
$$;

REVOKE ALL ON FUNCTION public.admin_settlement_summary(timestamptz, timestamptz) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_settlement_summary(timestamptz, timestamptz) TO authenticated, service_role;

CREATE OR REPLACE FUNCTION public.admin_settlement_by_store(
  p_from timestamptz DEFAULT NULL,
  p_to   timestamptz DEFAULT NULL
) RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
  WITH win AS (
    SELECT COALESCE(p_from, now() - interval '30 days') AS f,
           COALESCE(p_to, now()) AS t
  )
  SELECT COALESCE(jsonb_agg(to_jsonb(t) ORDER BY t.company_net DESC), '[]'::jsonb)
  FROM (
    SELECT e.store_id,
           COALESCE(s.name, 'Store #' || e.store_id) AS store_name,
           count(*) AS orders,
           round(sum(e.customer_total), 2) AS customer_revenue,
           round(sum(e.store_goods_share), 2) AS store_share,
           round(sum(e.partner_payout), 2) AS partner_share,
           round(sum(e.gateway_fee), 2) AS gateway_fees,
           round(sum(e.company_net), 2) AS company_net
      FROM public.grocery_settlement_entries e
      LEFT JOIN public.grocery_shops s ON s.id = e.store_id
      CROSS JOIN win
     WHERE public.is_admin()
       AND e.created_at >= win.f AND e.created_at < win.t
       AND e.order_status NOT IN ('CUSTOMER_CANCELLED', 'STORE_REJECTED', 'AWAITING_PAYMENT')
     GROUP BY e.store_id, s.name
  ) t;
$$;

REVOKE ALL ON FUNCTION public.admin_settlement_by_store(timestamptz, timestamptz) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_settlement_by_store(timestamptz, timestamptz) TO authenticated, service_role;

CREATE OR REPLACE FUNCTION public.admin_settlement_by_partner(
  p_from timestamptz DEFAULT NULL,
  p_to   timestamptz DEFAULT NULL
) RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
  WITH win AS (
    SELECT COALESCE(p_from, now() - interval '30 days') AS f,
           COALESCE(p_to, now()) AS t
  )
  SELECT COALESCE(jsonb_agg(to_jsonb(t) ORDER BY t.deliveries DESC), '[]'::jsonb)
  FROM (
    SELECT e.delivery_partner_id,
           COALESCE(d.full_name, 'Unassigned') AS partner_name,
           count(*) AS deliveries,
           round(sum(e.partner_payout), 2) AS partner_share,
           round(sum(e.company_delivery_share), 2) AS company_delivery_share
      FROM public.grocery_settlement_entries e
      LEFT JOIN public.delivery_partners d ON d.id = e.delivery_partner_id
      CROSS JOIN win
     WHERE public.is_admin()
       AND e.created_at >= win.f AND e.created_at < win.t
       AND e.order_status NOT IN ('CUSTOMER_CANCELLED', 'STORE_REJECTED', 'AWAITING_PAYMENT')
     GROUP BY e.delivery_partner_id, d.full_name
  ) t;
$$;

REVOKE ALL ON FUNCTION public.admin_settlement_by_partner(timestamptz, timestamptz) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_settlement_by_partner(timestamptz, timestamptz) TO authenticated, service_role;

CREATE OR REPLACE FUNCTION public.admin_settlement_orders(
  p_from  timestamptz DEFAULT NULL,
  p_to    timestamptz DEFAULT NULL,
  p_limit int DEFAULT 200
) RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
  WITH win AS (
    SELECT COALESCE(p_from, now() - interval '30 days') AS f,
           COALESCE(p_to, now()) AS t
  )
  SELECT COALESCE(jsonb_agg(to_jsonb(t) ORDER BY t.created_at DESC), '[]'::jsonb)
  FROM (
    SELECT e.order_id, e.order_no, e.order_status, e.payment_method, e.payment_status,
           e.special_discount_applied,
           COALESCE(s.name, '') AS store_name,
           COALESCE(d.full_name, '') AS partner_name,
           e.product_collected, e.delivery_collected, e.customer_total,
           e.store_goods_share, e.partner_payout, e.company_goods_share, e.company_delivery_share,
           e.gateway_fee, e.company_net, e.is_settleable, e.store_payout_id, e.created_at
      FROM public.grocery_settlement_entries e
      LEFT JOIN public.grocery_shops s ON s.id = e.store_id
      LEFT JOIN public.delivery_partners d ON d.id = e.delivery_partner_id
      CROSS JOIN win
     WHERE public.is_admin()
       AND e.created_at >= win.f AND e.created_at < win.t
     ORDER BY e.created_at DESC
     LIMIT GREATEST(p_limit, 1)
  ) t;
$$;

REVOKE ALL ON FUNCTION public.admin_settlement_orders(timestamptz, timestamptz, int) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_settlement_orders(timestamptz, timestamptz, int) TO authenticated, service_role;

-- ---------------------------------------------------------------------------
-- 4. Store payout lifecycle
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.admin_run_store_payouts(
  p_dry_run boolean DEFAULT false,
  p_ref     date    DEFAULT current_date
) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
  v_start date; v_end date; v_pay date;
  v_rec RECORD;
  v_pid bigint;
  v_stores int := 0;
  v_orders int := 0;
  v_total  numeric := 0;
BEGIN
  IF NOT (auth.uid() IS NULL OR public.is_admin()) THEN RAISE EXCEPTION 'UNAUTHORIZED'; END IF;

  SELECT period_start, period_end, payout_date INTO v_start, v_end, v_pay
    FROM public.delivery_payout_period(p_ref);

  FOR v_rec IN
    SELECT e.store_id,
           count(*)::int AS cnt,
           COALESCE(sum(e.store_goods_share), 0) AS goods
      FROM public.grocery_settlement_entries e
      LEFT JOIN public.grocery_delivery_details dd ON dd.order_id = e.order_id
     WHERE e.is_settleable
       AND e.store_payout_id IS NULL
       AND e.store_id IS NOT NULL
       AND COALESCE(dd.delivered_at, e.updated_at)::date <= v_end
     GROUP BY e.store_id
  LOOP
    v_stores := v_stores + 1;
    v_orders := v_orders + v_rec.cnt;
    v_total  := v_total + v_rec.goods;
    CONTINUE WHEN p_dry_run;

    INSERT INTO public.store_payouts
      (store_id, period_start, period_end, scheduled_payout_date,
       order_count, goods_amount, adjustment, total_amount, status)
    VALUES
      (v_rec.store_id, v_start, v_end, v_pay,
       v_rec.cnt, v_rec.goods, 0, v_rec.goods, 'pending')
    ON CONFLICT (store_id, period_start, period_end) DO UPDATE SET
      order_count  = public.store_payouts.order_count + EXCLUDED.order_count,
      goods_amount = public.store_payouts.goods_amount + EXCLUDED.goods_amount,
      total_amount = public.store_payouts.total_amount + EXCLUDED.total_amount,
      updated_at   = now()
    RETURNING id INTO v_pid;

    UPDATE public.grocery_settlement_entries e
       SET store_payout_id = v_pid, updated_at = now()
      FROM public.grocery_delivery_details dd
     WHERE dd.order_id = e.order_id
       AND e.is_settleable
       AND e.store_payout_id IS NULL
       AND e.store_id = v_rec.store_id
       AND COALESCE(dd.delivered_at, e.updated_at)::date <= v_end;
  END LOOP;

  RETURN jsonb_build_object(
    'dry_run', p_dry_run, 'period_start', v_start, 'period_end', v_end,
    'payout_date', v_pay, 'stores', v_stores, 'orders', v_orders,
    'total_amount', round(v_total, 2));
END $$;

REVOKE ALL ON FUNCTION public.admin_run_store_payouts(boolean, date) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_run_store_payouts(boolean, date) TO authenticated, service_role;

CREATE OR REPLACE FUNCTION public.admin_list_store_payouts(
  p_status text DEFAULT NULL,
  p_limit  int  DEFAULT 200
) RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
  SELECT COALESCE(jsonb_agg(to_jsonb(t) ORDER BY t.scheduled_payout_date DESC, t.id DESC), '[]'::jsonb)
  FROM (
    SELECT p.id, p.store_id, s.name AS store_name, s.phone AS store_phone,
           p.period_start, p.period_end, p.scheduled_payout_date,
           p.order_count, p.goods_amount, p.adjustment, p.total_amount,
           p.status, p.approved_at, p.paid_at, p.notes, p.created_at
      FROM public.store_payouts p
      LEFT JOIN public.grocery_shops s ON s.id = p.store_id
     WHERE public.is_admin()
       AND (p_status IS NULL OR p_status = '' OR p_status = 'all' OR p.status = p_status)
     ORDER BY p.scheduled_payout_date DESC, p.id DESC
     LIMIT GREATEST(p_limit, 1)
  ) t;
$$;

REVOKE ALL ON FUNCTION public.admin_list_store_payouts(text, int) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_list_store_payouts(text, int) TO authenticated, service_role;

CREATE OR REPLACE FUNCTION public.admin_approve_store_payout(p_payout_id bigint)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_row public.store_payouts;
BEGIN
  IF NOT public.is_admin() THEN RAISE EXCEPTION 'UNAUTHORIZED'; END IF;
  UPDATE public.store_payouts
     SET status = 'approved', approved_at = now(), approved_by = auth.uid(), updated_at = now()
   WHERE id = p_payout_id AND status = 'pending'
   RETURNING * INTO v_row;
  IF v_row.id IS NULL THEN RAISE EXCEPTION 'PAYOUT_NOT_APPROVABLE'; END IF;
  RETURN to_jsonb(v_row);
END $$;

REVOKE ALL ON FUNCTION public.admin_approve_store_payout(bigint) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_approve_store_payout(bigint) TO authenticated, service_role;

CREATE OR REPLACE FUNCTION public.admin_mark_store_payout_paid(
  p_payout_id bigint, p_notes text DEFAULT ''
) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_row public.store_payouts;
BEGIN
  IF NOT public.is_admin() THEN RAISE EXCEPTION 'UNAUTHORIZED'; END IF;
  UPDATE public.store_payouts
     SET status = 'paid', paid_at = now(), paid_by = auth.uid(),
         notes = COALESCE(p_notes, notes), updated_at = now()
   WHERE id = p_payout_id AND status IN ('pending', 'approved')
   RETURNING * INTO v_row;
  IF v_row.id IS NULL THEN RAISE EXCEPTION 'PAYOUT_NOT_FOUND'; END IF;
  RETURN to_jsonb(v_row);
END $$;

REVOKE ALL ON FUNCTION public.admin_mark_store_payout_paid(bigint, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_mark_store_payout_paid(bigint, text) TO authenticated, service_role;

CREATE OR REPLACE FUNCTION public.admin_cancel_store_payout(p_payout_id bigint)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_row public.store_payouts;
BEGIN
  IF NOT public.is_admin() THEN RAISE EXCEPTION 'UNAUTHORIZED'; END IF;
  UPDATE public.grocery_settlement_entries
     SET store_payout_id = NULL, updated_at = now()
   WHERE store_payout_id = p_payout_id;
  UPDATE public.store_payouts
     SET status = 'cancelled', updated_at = now()
   WHERE id = p_payout_id
   RETURNING * INTO v_row;
  IF v_row.id IS NULL THEN RAISE EXCEPTION 'PAYOUT_NOT_FOUND'; END IF;
  RETURN to_jsonb(v_row);
END $$;

REVOKE ALL ON FUNCTION public.admin_cancel_store_payout(bigint) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_cancel_store_payout(bigint) TO authenticated, service_role;

-- ---------------------------------------------------------------------------
-- 5. Manual re-snapshot (admin)
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.admin_settlement_refresh_all()
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_n int := 0; o record;
BEGIN
  IF NOT public.is_admin() THEN RAISE EXCEPTION 'UNAUTHORIZED'; END IF;
  FOR o IN SELECT id FROM public.grocery_orders LOOP
    PERFORM public.grocery_settlement_refresh(o.id);
    v_n := v_n + 1;
  END LOOP;
  RETURN jsonb_build_object('refreshed', v_n);
END $$;

REVOKE ALL ON FUNCTION public.admin_settlement_refresh_all() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_settlement_refresh_all() TO authenticated, service_role;

DO $$ BEGIN
  RAISE NOTICE '065: settlement admin + store payout lifecycle ready.';
END $$;
