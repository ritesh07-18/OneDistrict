-- ===========================================================================
-- 066_grocery_orders_view_option_b.sql
--
-- Expose the Option-B money columns on the customer/store order view so the
-- invoice and checkout can show the goods value the customer actually paid
-- (`product_collected`) alongside the printed MRP (`mrp_subtotal`).
--
-- Body mirrors 059; three columns appended at the end.
--
-- Apply: supabase db query --linked -f supabase/migrations/066_grocery_orders_view_option_b.sql
-- ===========================================================================

CREATE OR REPLACE VIEW public.v_grocery_orders
WITH (security_invoker = true) AS
SELECT o.id,
       o.order_no,
       o.customer_id,
       o.store_id,
       o.order_type,
       o.customer_name,
       o.customer_phone,
       o.subtotal,
       o.delivery_charge,
       o.total,
       o.delivery_address,
       o.delivery_landmark,
       o.delivery_instructions,
       o.payment_method,
       o.payment_status,
       o.status,
       o.delay_reason,
       o.rejection_reason,
       o.created_at,
       o.updated_at,
       st.name AS store_name,
       st.operating_status AS store_operating_status,
       u.user_metadata_name,
       dd.delivery_person_name,
       dd.delivery_person_phone,
       dd.dispatched_at,
       dd.delivered_at,
       o.tax_total,
       o.cgst_total,
       o.sgst_total,
       o.discount_total,
       o.paid_amount,
       o.refund_amount,
       o.refund_status,
       o.refund_id,
       o.refunded_at,
       o.delivery_partner_id,
       dp.full_name AS delivery_partner_name,
       dp.phone AS delivery_partner_phone,
       o.mrp_subtotal,
       o.product_collected,
       o.special_discount_applied
FROM public.grocery_orders o
JOIN public.grocery_shops st ON st.id = o.store_id
LEFT JOIN LATERAL (
  SELECT COALESCE(p.name, ''::text) AS user_metadata_name
  FROM public.profiles p
  WHERE p.id = o.customer_id
) u ON true
LEFT JOIN public.grocery_delivery_details dd ON dd.order_id = o.id
LEFT JOIN public.delivery_partners dp ON dp.id = o.delivery_partner_id;

REVOKE ALL ON public.v_grocery_orders FROM anon, authenticated;
GRANT SELECT ON public.v_grocery_orders TO anon, authenticated;

DO $$ BEGIN
  RAISE NOTICE '066: v_grocery_orders exposes Option-B money columns.';
END $$;
