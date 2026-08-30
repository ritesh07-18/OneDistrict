-- ============================================================
-- ADMIN PASSWORD RESET (Option A - Admin-Assisted Reset)
-- Run this entire file in your Supabase SQL Editor (Dashboard > SQL Editor).
-- Safe to re-run (CREATE OR REPLACE FUNCTION).
--
-- This replaces email-based password recovery. Users sign up with a phone
-- number (login email is <phone>@onedistrict.app), so there is no real email
-- to send a reset link to. Instead:
--   1. User sees "contact admin" guidance in the app.
--   2. Admin opens Admin Panel > Reset User Password, enters the phone number
--      and a new password.
--   3. This function (guarded to admins only) resets the password instantly.
-- ============================================================

CREATE OR REPLACE FUNCTION public.admin_reset_password(
  p_phone text,
  p_password text
)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions
AS $$
DECLARE
  v_uid uuid;
BEGIN
  -- Only admins (is_admin JWT claim OR the admin email) can call this.
  IF NOT (
    coalesce(auth.jwt() ->> 'is_admin', 'false') = 'true'
    OR auth.jwt() ->> 'email' = '7398500509@onedistrict.app'
  ) THEN
    RAISE EXCEPTION 'Not authorized';
  END IF;

  IF p_password IS NULL OR length(p_password) < 6 THEN
    RAISE EXCEPTION 'Password must be at least 6 characters';
  END IF;

  -- Find the user by phone number. We check several places the phone is stored:
  -- user metadata (set at signup), the auth.users phone column, and the
  -- generated email <phone>@onedistrict.app used for login.
  SELECT id INTO v_uid
  FROM auth.users
  WHERE raw_user_meta_data ->> 'phone' = p_phone
     OR phone = p_phone
     OR email = p_phone || '@onedistrict.app'
  ORDER BY created_at
  LIMIT 1;

  IF v_uid IS NULL THEN
    RETURN false;
  END IF;

  -- Reset the password with a bcrypt hash directly. GoTrue (Supabase Auth)
  -- verifies logins against this column, so the new password works immediately.
  UPDATE auth.users
  SET encrypted_password = crypt(p_password, gen_salt('bf', 10)),
      updated_at = now()
  WHERE id = v_uid;

  RETURN true;
END;
$$;

-- Make sure the bcrypt helpers (pgcrypto) are available (no-op if installed).
CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- Only signed-in users can call this; anonymous users are blocked outright.
REVOKE EXECUTE ON FUNCTION public.admin_reset_password(text, text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.admin_reset_password(text, text) TO authenticated;