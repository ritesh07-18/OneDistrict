import 'package:flutter_dotenv/flutter_dotenv.dart';

const String _envUrl = String.fromEnvironment('SUPABASE_URL');
const String _envAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');
const String _envRazorpayKeyId = String.fromEnvironment('RAZORPAY_KEY_ID');

String get supabaseUrl =>
    _envUrl.isNotEmpty ? _envUrl : (dotenv.env['SUPABASE_URL'] ?? '');
String get supabaseAnonKey =>
    _envAnonKey.isNotEmpty ? _envAnonKey : (dotenv.env['SUPABASE_ANON_KEY'] ?? '');

/// Razorpay publishable key — safe to ship in the client. The *secret* only
/// ever exists inside the Supabase Edge Functions.
String get razorpayKeyId =>
    _envRazorpayKeyId.isNotEmpty
        ? _envRazorpayKeyId
        : (dotenv.env['RAZORPAY_KEY_ID'] ?? '');