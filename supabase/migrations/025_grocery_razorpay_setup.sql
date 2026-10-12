-- Grocery Razorpay gateway columns.
--
-- Mirrors the events gateway flow: orders with payment_method='online' are
-- created with payment_status='pending', the app opens a Razorpay checkout
-- via the `grocery-create-order` edge function, and on success
-- `grocery-verify` verifies the HMAC signature and flips payment_status to
-- 'paid' (stamping gateway_payment_id / gateway_signature).
--
-- Run once in Supabase SQL Editor (or via: supabase db query --linked -f supabase/migrations/025_grocery_razorpay_setup.sql)

ALTER TABLE grocery_orders
  ADD COLUMN IF NOT EXISTS gateway_order_id   TEXT DEFAULT '',
  ADD COLUMN IF NOT EXISTS gateway_payment_id TEXT DEFAULT '',
  ADD COLUMN IF NOT EXISTS gateway_signature  TEXT DEFAULT '';