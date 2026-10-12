-- ---------------------------------------------------------------------------
-- 031_missing_rpcs_setup.sql
--
-- WHY THIS FILE EXISTS
--   Four functions are called from the Flutter client but were never committed
--   as a migration, so the schema in this repository could not reproduce them.
--   Auditing every `.rpc('...')` call site in lib/ against
--   `CREATE FUNCTION` in supabase/migrations/ found exactly these four gaps:
--
--     1. check_phone_exists(p_phone)              login_screen.dart:52
--     2. admin_store_vendors()                   grocery_service.dart:649
--     3. admin_search_users(p_query)              grocery_service.dart:657
--     4. admin_assign_store_owner(p_store_id, p_owner_id)
--                                                grocery_service.dart:667
--
--   1 is the most severe: it runs on EVERY login attempt, before
--   signInWithPassword, to decide whether to show the "no such account" dialog.
--   A fresh database built from 001-030 therefore fails every login.
--
--   These functions evidently exist in the live database (the app ships), which
--   means the production schema has drifted from the repository. This migration
--   closes that gap. It is written to be safe to run against a database that
--   already has them: CREATE OR REPLACE, and the bodies below match how the
--   client consumes the results.
--
--   Re-run audit after applying: every `.rpc('x')` in lib/ should have a
--   matching CREATE FUNCTION here.
-- ---------------------------------------------------------------------------

-- ---------------------------------------------------------------------------
-- SECTION 1 - public.check_phone_exists(p_phone text)
-- ---------------------------------------------------------------------------
-- Called by login_screen.dart BEFORE authentication, so it must be executable
-- by `anon` (there is no JWT yet). That makes it a deliberate, narrow
-- account-enumeration oracle: it reveals only whether ONE specific phone number
-- has an account, which is what the "no account, sign up?" dialog needs. It
-- returns a boolean and nothing else - no user id, no email, no profile.
--
-- SECURITY DEFINER is required: auth.users is not readable by anon, and the
-- profiles RLS policies only cover authenticated callers.
--
-- The auth layer is email-based while the product is phone-based; login and
-- signup synthesise "<phone>@onedistrict.app". See kAuthEmailDomain in
-- lib/core/constants/app_constants.dart. The domain is repeated here because a
-- Postgres function cannot read a Dart constant - keep the two in sync.
--
-- NOTE: if a real Supabase project has custom phone-based sign-in enabled
-- instead, the phone lives in auth.users.phone rather than in the synthesised
-- email. This function checks the email form first and falls back to the phone
-- column, so it is correct under either scheme.
-- ---------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION public.check_phone_exists(p_phone text)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $fn$
  SELECT EXISTS (
    SELECT 1
    FROM auth.users u
    WHERE u.email = btrim(p_phone) || '@onedistrict.app'
       OR u.phone = btrim(p_phone)
  );
$fn$;

REVOKE ALL    ON FUNCTION public.check_phone_exists(text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.check_phone_exists(text) TO anon, authenticated, service_role;


-- ---------------------------------------------------------------------------
-- SECTION 2 - public.admin_store_vendors()
-- ---------------------------------------------------------------------------
-- Consumed by store_vendors_admin_screen.dart. The screen reads these exact
-- keys, so the column list is part of the contract:
--
--   store_id         -> (store['store_id'] as num).toInt()   (lines 63, 159)
--   store_name       -> tile title                           (line 274)
--   store_location   -> tile subtitle, may be empty          (line 276)
--   owner_name       -> vendor name, null when unassigned    (line 247)
--   owner_phone      -> vendor phone, '' when unassigned     (line 248)
--
-- grocery_shops.store_owner_id was added by 014_grocery_ordering_setup.sql and
-- references auth.users(id). The vendor's display name and phone come from
-- public.profiles (columns id/name/phone), LEFT JOINed so an unassigned store
-- still appears in the list.
--
-- Authorized with public.is_admin() - the canonical gate hardened in
-- 030_security_advisor_fix.sql. SECURITY DEFINER is required because the
-- profiles SELECT policies would otherwise hide the rows from this function's
-- own policy evaluation.
-- ---------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION public.admin_store_vendors()
RETURNS TABLE (
  store_id        bigint,
  store_name      text,
  store_location  text,
  owner_name      text,
  owner_phone     text
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $fn$
  SELECT
    s.id,
    s.name,
    COALESCE(s.location, ''),
    p.name,
    COALESCE(p.phone, '')
  FROM public.grocery_shops s
  LEFT JOIN public.profiles p ON p.id = s.store_owner_id
  WHERE public.is_admin()
  ORDER BY s.name;
$fn$;

REVOKE ALL    ON FUNCTION public.admin_store_vendors() FROM PUBLIC;
REVOKE ALL    ON FUNCTION public.admin_store_vendors() FROM anon;
GRANT EXECUTE ON FUNCTION public.admin_store_vendors() TO authenticated, service_role;


-- ---------------------------------------------------------------------------
-- SECTION 3 - public.admin_search_users(p_query text)
-- ---------------------------------------------------------------------------
-- Called from the "assign vendor" dialog (store_vendors_admin_screen.dart:94)
-- as the admin types. The screen reads:
--
--   id       -> passed back as p_owner_id (line 127)
--   name     -> list tile title      (line 122)
--   phone    -> list tile subtitle   (line 124)
--   email    -> subtitle fallback    (line 124)
--
-- Matches on phone or name, case-insensitively, and deliberately does NOT
-- match on email: the email is the synthetic "<phone>@onedistrict.app" address,
-- so an email search would just be a second phone search while also exposing
-- the synthetic address.
--
-- The result is limited to 30 rows because it runs on every keystroke against
-- the full user table. p_query is matched with a prefix-anchored LIKE on
-- purpose; an unanchored '%q%' scan on auth.users is a slow sequential search.
-- ---------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION public.admin_search_users(p_query text)
RETURNS TABLE (
  id     uuid,
  name   text,
  phone  text,
  email  text
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $fn$
  SELECT
    p.id,
    COALESCE(p.name, ''),
    COALESCE(p.phone, ''),
    COALESCE(u.email, '')
  FROM public.profiles p
  LEFT JOIN auth.users u ON u.id = p.id
  WHERE public.is_admin()
    AND (
      COALESCE(p.phone, '') ILIKE btrim(p_query) || '%'
      OR COALESCE(p.name, '')  ILIKE '%' || btrim(p_query) || '%'
    )
  ORDER BY COALESCE(p.name, '')
  LIMIT 30;
$fn$;

REVOKE ALL    ON FUNCTION public.admin_search_users(text) FROM PUBLIC;
REVOKE ALL    ON FUNCTION public.admin_search_users(text) FROM anon;
GRANT EXECUTE ON FUNCTION public.admin_search_users(text) TO authenticated, service_role;


-- ---------------------------------------------------------------------------
-- SECTION 4 - public.admin_assign_store_owner(p_store_id bigint, p_owner_id uuid)
-- ---------------------------------------------------------------------------
-- Assigns or clears a store's vendor. grocery_service.dart:665 calls it with
-- ownerId: null to clear (store_vendors_admin_screen.dart:177), so p_owner_id
-- must be nullable and NULL means "remove the vendor".
--
-- grocery_shops.store_owner_id references auth.users(id). Passing an id that is
-- not a real auth user would raise a foreign-key violation, so the id is
-- validated here first and a clear, non-verbose error is raised instead. The
-- message is deliberately generic: an admin-only function should not confirm
-- which user ids exist to a caller who is not an admin.
--
-- returns void - the client ignores the result and re-reads the list.
-- ---------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION public.admin_assign_store_owner(
  p_store_id bigint,
  p_owner_id uuid
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $fn$
BEGIN
  IF NOT public.is_admin() THEN
    RAISE EXCEPTION 'Not authorised'
      USING ERRCODE = '42501';
  END IF;

  IF NOT EXISTS (SELECT 1 FROM public.grocery_shops WHERE id = p_store_id) THEN
    RAISE EXCEPTION 'Store not found'
      USING ERRCODE = 'P0002';
  END IF;

  -- NULL clears the vendor, which is a valid operation and skips validation.
  IF p_owner_id IS NOT NULL
     AND NOT EXISTS (SELECT 1 FROM auth.users WHERE id = p_owner_id) THEN
    RAISE EXCEPTION 'User not found'
      USING ERRCODE = 'P0002';
  END IF;

  UPDATE public.grocery_shops
     SET store_owner_id = p_owner_id
   WHERE id = p_store_id;
END;
$fn$;

REVOKE ALL    ON FUNCTION public.admin_assign_store_owner(bigint, uuid) FROM PUBLIC;
REVOKE ALL    ON FUNCTION public.admin_assign_store_owner(bigint, uuid) FROM anon;
GRANT EXECUTE ON FUNCTION public.admin_assign_store_owner(bigint, uuid) TO authenticated, service_role;


-- ---------------------------------------------------------------------------
-- SECTION 5 - Post-conditions
-- ---------------------------------------------------------------------------
-- Assert the shape of what was installed: signatures and grants. These checks
-- are deliberately context-independent.
--
-- An earlier draft of this section asserted that admin_store_vendors() returns
-- unassigned stores, by calling the function and comparing against the table.
-- That assertion is WRONG and was removed: the function filters on
-- public.is_admin(), which is false while the migration itself is running
-- (there is no auth.uid() for the migration role), so it returns zero rows and
-- the assertion would report every unassigned store as "hidden" and abort the
-- migration. The LEFT JOIN that guarantees unassigned stores are returned is
-- asserted by reading the function definition instead.
-- ---------------------------------------------------------------------------

DO $assert$
DECLARE
  v_missing text;
BEGIN
  -- 1. All four functions exist with the exact signatures the client calls.
  --    supabase-js sends named params, so a renamed parameter breaks the call
  --    just as badly as a missing function.
  IF to_regprocedure('public.check_phone_exists(text)') IS NULL THEN
    v_missing := 'check_phone_exists(text)';
  ELSIF to_regprocedure('public.admin_store_vendors()') IS NULL THEN
    v_missing := 'admin_store_vendors()';
  ELSIF to_regprocedure('public.admin_search_users(text)') IS NULL THEN
    v_missing := 'admin_search_users(text)';
  ELSIF to_regprocedure('public.admin_assign_store_owner(bigint, uuid)') IS NULL THEN
    v_missing := 'admin_assign_store_owner(bigint, uuid)';
  END IF;

  IF v_missing IS NOT NULL THEN
    RAISE EXCEPTION 'Expected function public.% was not created', v_missing;
  END IF;

  -- 2. Parameter names must match what grocery_service.dart / login_screen.dart
  --    send as `params:` keys.
  IF NOT EXISTS (
    SELECT 1
    FROM pg_proc p
    JOIN pg_namespace n ON n.oid = p.pronamespace
    WHERE n.nspname = 'public'
      AND p.proname = 'admin_assign_store_owner'
      AND p.pronargs = 2
      AND EXISTS (
        SELECT 1 FROM unnest(p.proargnames) AS n(name)
        WHERE name = 'p_store_id'
      )
      AND EXISTS (
        SELECT 1 FROM unnest(p.proargnames) AS n(name)
        WHERE name = 'p_owner_id'
      )
  ) THEN
    RAISE EXCEPTION
      'admin_assign_store_owner must take (p_store_id bigint, p_owner_id uuid)';
  END IF;

  -- 3. Grants. The three admin functions must NOT be reachable by anon;
  --    check_phone_exists MUST be, because it runs before sign-in.
  IF has_function_privilege('anon', 'public.admin_store_vendors()', 'EXECUTE') THEN
    RAISE EXCEPTION 'anon must not be able to call public.admin_store_vendors()';
  END IF;

  IF has_function_privilege('anon', 'public.admin_search_users(text)', 'EXECUTE') THEN
    RAISE EXCEPTION 'anon must not be able to call public.admin_search_users(text)';
  END IF;

  IF has_function_privilege('anon', 'public.admin_assign_store_owner(bigint, uuid)', 'EXECUTE') THEN
    RAISE EXCEPTION 'anon must not be able to call public.admin_assign_store_owner()';
  END IF;

  IF NOT has_function_privilege('anon', 'public.check_phone_exists(text)', 'EXECUTE') THEN
    RAISE EXCEPTION
      'anon must be able to call public.check_phone_exists(text); login calls it before sign-in';
  END IF;

  -- 4. admin_store_vendors() must LEFT JOIN profiles, otherwise a store with no
  --    vendor disappears and the admin cannot assign one. Read the definition
  --    rather than calling the function (see the note above).
  IF NOT EXISTS (
    SELECT 1
    FROM pg_proc p
    JOIN pg_namespace n ON n.oid = p.pronamespace
    WHERE n.nspname = 'public'
      AND p.proname = 'admin_store_vendors'
      AND pg_get_functiondef(p.oid) ~* 'left\s+join\s+public\.profiles'
  ) THEN
    RAISE EXCEPTION
      'admin_store_vendors() must LEFT JOIN public.profiles so unassigned stores are still listed';
  END IF;
END;
$assert$;
