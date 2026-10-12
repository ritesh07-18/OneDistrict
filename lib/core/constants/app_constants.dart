/// Application-wide constants that are shared across more than one feature.
///
/// Rule of thumb: if a literal is needed by two or more features, or encodes a
/// product/brand decision rather than a value owned by one screen, it belongs
/// here instead of being re-typed at each call site.
library;

/// Identity of the OneDistrict administrator account.
///
/// Used as a fallback admin gate in the client services. The authoritative,
/// database-side check is `public.is_admin()` (see
/// `supabase/migrations/030_security_advisor_fix.sql`) which reads
/// `public.profiles.role`. This constant mirrors the same rule for the client
/// and for the SQL policies that still compare the non-forgeable
/// `auth.jwt() ->> 'email'` claim.
///
/// Treat this as configuration, not a secret: it is an account address, not a
/// credential. It is deliberately NOT read from the environment because the
/// Supabase RLS policies hardcode the same value, so making it configurable
/// here would desynchronise the two.
const String kAdminEmail = '7398500509@onedistrict.app';

/// Synthetic email domain used for phone-number sign-in.
///
/// The auth layer is email-based, but the product is phone-based: the login and
/// signup screens build `"<phone>@onedistrict.app"` as the Supabase auth email.
/// Keeping the domain in one place means login and signup can never drift.
const String kAuthEmailDomain = 'onedistrict.app';

/// Display name of the product, used for the `MaterialApp` title and the
/// service-worker / manifest metadata.
const String kAppName = 'OneDistrict';
