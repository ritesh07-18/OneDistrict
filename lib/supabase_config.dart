import 'package:flutter_dotenv/flutter_dotenv.dart';

const String _envUrl = String.fromEnvironment('SUPABASE_URL');
const String _envAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

String get supabaseUrl =>
    _envUrl.isNotEmpty ? _envUrl : (dotenv.env['SUPABASE_URL'] ?? '');
String get supabaseAnonKey =>
    _envAnonKey.isNotEmpty ? _envAnonKey : (dotenv.env['SUPABASE_ANON_KEY'] ?? '');