import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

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

  /// Soft bounds for the district. The picker lets the user pan a little
  /// beyond these, so this is used to bias the map, not to hard-clamp it.
  static final LatLngBounds districtBounds = LatLngBounds(
    const LatLng(26.80, 81.80),
    const LatLng(27.95, 82.95),
  );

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
