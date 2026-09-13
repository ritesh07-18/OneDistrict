/// Central error-to-message presenter.
///
/// Any unknown/technical error (network, Supabase, Postgres, auth exceptions,
/// plugin failures...) is collapsed to a single generic, user-safe message so
/// raw error text is never shown in the UI. Call sites that support the app's
/// LanguageProvider pass `tr('error_generic')` via [fallback].
String userErrorMessage(Object? error, {String fallback = 'Something went wrong. Please try again.'}) {
  return fallback;
}