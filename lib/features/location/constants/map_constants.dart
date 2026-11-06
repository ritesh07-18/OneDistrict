import 'package:google_maps_flutter/google_maps_flutter.dart';

/// District-level geography shared by every map surface.
///
/// OneDistrict serves a single district (Balrampur, Uttar Pradesh), so the
/// map defaults and panning limits are anchored here rather than being
/// scattered across screens.
class MapConstants {
  MapConstants._();

  /// Geographic centre of Balrampur district, used before the user picks a
  /// point.
  static const LatLng districtCenter = LatLng(27.4333, 82.1833);

  /// Raw corner coordinates of the district box (used by [withinDistrict]).
  static const double _swLat = 26.80;
  static const double _swLng = 81.80;
  static const double _neLat = 27.95;
  static const double _neLng = 82.95;

  /// Extra slack (~15 km) around the box so border-side localities still pass.
  static const double districtMarginDeg = 0.15;

  /// Whether a coordinate sits inside Balrampur district (with a small margin).
  static bool withinDistrict(double? lat, double? lng) {
    if (lat == null || lng == null) return false;
    if (!lat.isFinite || !lng.isFinite) return false;
    return lat >= _swLat - districtMarginDeg &&
        lat <= _neLat + districtMarginDeg &&
        lng >= _swLng - districtMarginDeg &&
        lng <= _neLng + districtMarginDeg;
  }

  /// Approximate centre of each supported city/town (the `district` column).
  static const Map<String, LatLng> cityCenters = {
    'Balrampur': LatLng(27.4333, 82.1833),
    'Tulsipur': LatLng(27.5500, 82.4200),
    'Utraula': LatLng(27.3200, 82.4200),
    'Pachperwa': LatLng(27.5500, 82.6500),
  };

  static const double defaultZoom = 12;
  static const double cityZoom = 13;
  static const double pickerZoom = 16;
  static const double previewZoom = 15;
  static const double minZoom = 8;
  static const double maxZoom = 20;

  /// Centre for a city name, falling back to the district centre.
  static LatLng centerForCity(String? city) =>
      cityCenters[city] ?? districtCenter;
}
