-- ============================================================
-- DISTANCE-BASED GROCERY DELIVERY FEE
--
-- Makes the default delivery fee scale with the distance between the
-- store's map pin and the customer's map-picked location.
--
-- Before this migration the only seeded rule was a flat
-- "free delivery above <threshold>, else <flat fee>" row in
-- `promo_delivery_rules` (migration 041), so checkout ignored distance.
-- This migration repurposes that untouched auto-seeded row into a
-- `base_plus_distance` rule and adds a higher-precedence `free_above`
-- rule so large orders still deliver free.
--
--   fee = base_fee + per_km * distance_km, clamped to [min_fee, max_fee]
--
-- Everything stays editable in Admin -> Promotions -> Delivery Rules.
-- No function changes: `promo_compute_delivery` already implements the
-- `base_plus_distance` rule type, and `grocery_place_order` already uses
-- `promo_compute_delivery` for the authoritative charge.
--
-- Idempotent + safe to re-run. Apply:
--   supabase db query --linked -f supabase/migrations/046_distance_delivery_fee.sql
-- ============================================================

-- 1. Repurpose the untouched auto-seeded default rule (global free_above)
--    into the distance rule, but only if no distance rule exists yet.
UPDATE public.promo_delivery_rules
SET name       = 'Distance-based delivery',
    rule_type  = 'base_plus_distance',
    base_fee   = 20,
    free_above = NULL,
    per_km     = 10,
    min_fee    = 30,
    max_fee    = 150,
    priority   = 20,
    is_active  = true,
    updated_at = now()
WHERE id = (
  SELECT id FROM public.promo_delivery_rules
  WHERE rule_scope = 'global'
    AND rule_type  = 'free_above'
    AND name       = 'Default delivery'
  ORDER BY id
  LIMIT 1
)
AND NOT EXISTS (
  SELECT 1 FROM public.promo_delivery_rules b
  WHERE b.rule_scope = 'global'
    AND b.rule_type  = 'base_plus_distance'
    AND b.is_active
);

-- 2. Ensure a free-above-threshold rule exists (lower priority number ==
--    evaluated first) so orders at/above the threshold stay free.
INSERT INTO public.promo_delivery_rules
  (name, rule_scope, rule_type, base_fee, free_above, per_km, min_fee, max_fee, priority, is_active)
SELECT 'Free delivery above threshold', 'global', 'free_above', 0,
       COALESCE((SELECT value::numeric FROM public.grocery_config WHERE key = 'free_delivery_threshold'), 2000),
       0, NULL, NULL, 10, true
WHERE NOT EXISTS (
  SELECT 1 FROM public.promo_delivery_rules
  WHERE rule_scope = 'global' AND rule_type = 'free_above' AND is_active
);

-- 3. If a plain flat/free-above "Default delivery" row somehow survived
--    (e.g. a distance rule already existed), pull its priority below the
--    distance rule so it can never shadow distance pricing.
UPDATE public.promo_delivery_rules
SET priority = 10, updated_at = now()
WHERE rule_scope = 'global'
  AND rule_type  IN ('free_above', 'flat')
  AND name       = 'Default delivery'
  AND rule_type  = 'free_above';
