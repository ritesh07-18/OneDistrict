import 'package:flutter_dotenv/flutter_dotenv.dart';

const String _envGoogleMapsKey = String.fromEnvironment(
  'GOOGLE_MAPS_API_KEY',
  defaultValue: 'AIzaSyAzDsXblyvm7aDjqGiqOjEkNoCs8m-Ajzw',
);

String get googleMapsApiKey =>
    _envGoogleMapsKey.isNotEmpty
        ? _envGoogleMapsKey
        : (dotenv.env['GOOGLE_MAPS_API_KEY'] ?? 'AIzaSyAzDsXblyvm7aDjqGiqOjEkNoCs8m-Ajzw');

bool get hasGoogleMapsKey => googleMapsApiKey.isNotEmpty;
