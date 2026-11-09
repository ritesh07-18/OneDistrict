import 'package:flutter_dotenv/flutter_dotenv.dart';

const String _envUrl = String.fromEnvironment('SUPABASE_URL');
const String _envAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');
const String _envRazorpayKeyId = String.fromEnvironment('RAZORPAY_KEY_ID');

const String _defaultSupabaseUrl = 'https://ickujephaolrspezvpoi.supabase.co';
const String _defaultSupabaseAnonKey =
    'sb_publishable_HV7WwAXmjPZ-lWHUDCJTzg_8BQ3HR5H';
const String _defaultRazorpayKeyId = 'rzp_live_TbsvY5hE0A2fRh';

String get supabaseUrl {
  if (_envUrl.isNotEmpty) return _envUrl;
  final envVal = dotenv.env['SUPABASE_URL'];
  if (envVal != null && envVal.isNotEmpty) return envVal;
  return _defaultSupabaseUrl;
}

String get supabaseAnonKey {
  if (_envAnonKey.isNotEmpty) return _envAnonKey;
  final envVal = dotenv.env['SUPABASE_ANON_KEY'];
  if (envVal != null && envVal.isNotEmpty) return envVal;
  return _defaultSupabaseAnonKey;
}

/// Razorpay publishable key — safe to ship in the client. The *secret* only
/// ever exists inside the Supabase Edge Functions.
String get razorpayKeyId {
  if (_envRazorpayKeyId.isNotEmpty) return _envRazorpayKeyId;
  final envVal = dotenv.env['RAZORPAY_KEY_ID'];
  if (envVal != null && envVal.isNotEmpty) return envVal;
  return _defaultRazorpayKeyId;
}