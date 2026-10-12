import 'package:url_launcher/url_launcher.dart';

/// Opens external map apps / web maps.
///
/// Google Maps universal links are used because they resolve to the native
/// Maps app on Android/iOS and to the web map in a browser, with no extra
/// plugin or per-platform URL scheme handling.
class MapLinks {
  MapLinks._();

  /// Turn-by-turn directions to a coordinate.
  static Future<void> openDirections(double latitude, double longitude) async {
    await _launch(
      'https://www.google.com/maps/dir/?api=1&destination=$latitude,$longitude',
    );
  }

  /// Show a dropped pin at a coordinate.
  static Future<void> openPlace(double latitude, double longitude) async {
    await _launch(
      'https://www.google.com/maps/search/?api=1&query=$latitude,$longitude',
    );
  }

  /// Directions to a coordinate when one exists, otherwise a best-effort
  /// search for a free-text [address].
  ///
  /// Used for older listings and stores saved before map coordinates existed,
  /// so "Get directions" still works when all we have is an address string.
  static Future<void> openDirectionsTo({
    double? latitude,
    double? longitude,
    String? address,
  }) async {
    if (latitude != null && longitude != null) {
      return openDirections(latitude, longitude);
    }
    return openQuery(address ?? '');
  }

  /// Search for a free-text place (used when only an address string exists).
  static Future<void> openQuery(String query) async {
    final q = query.trim();
    if (q.isEmpty) return;
    await _launch(
      'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(q)}',
    );
  }

  static Future<void> _launch(String url) async {
    try {
      final uri = Uri.parse(url);
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      // best effort only
    }
  }
}
