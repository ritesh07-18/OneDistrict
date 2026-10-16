import 'package:flutter_dotenv/flutter_dotenv.dart';

const String _envUrl = String.fromEnvironment('SUPABASE_URL');
const String _envAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');
const String _envRazorpayKeyId = String.fromEnvironment('RAZORPAY_KEY_ID');

/// Reads a key from the bundled `.env`, or `''` when it was never loaded.
///
/// `dotenv.env` *throws* `NotInitializedError` when `.env` is absent — which is
/// always the case on web (config comes from `--dart-define`; the `.env` asset
/// is not served). Falling back to it unguarded would crash any screen that
/// reads a config value whenever the matching `--dart-define` is missing, so we
/// treat "not loaded" as "unset" instead.
String _dotenvValue(String key) =>
    dotenv.isInitialized ? (dotenv.env[key] ?? '') : '';

String get supabaseUrl =>
    _envUrl.isNotEmpty ? _envUrl : _dotenvValue('SUPABASE_URL');
String get supabaseAnonKey =>
    _envAnonKey.isNotEmpty ? _envAnonKey : _dotenvValue('SUPABASE_ANON_KEY');

/// Razorpay publishable key — safe to ship in the client. The *secret* only
/// ever exists inside the Supabase Edge Functions.
String get razorpayKeyId => _envRazorpayKeyId.isNotEmpty
    ? _envRazorpayKeyId
    : _dotenvValue('RAZORPAY_KEY_ID');