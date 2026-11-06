import 'dart:math' as math;

import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:onedistrict/features/location/config/geo_settings.dart';
import 'package:onedistrict/features/location/constants/map_constants.dart';
import 'package:onedistrict/features/location/models/picked_location.dart';

/// Distance maths and the radius filter behind "nearby listings".
///
/// A listing's position is its own pin when it has coordinates, otherwise the
/// centre of its town (the `district` column). That fallback keeps the hundreds
/// of pre-geolocation listings visible to nearby users instead of hiding them.
class Nearby {
  Nearby._();

  /// Default discovery radius in kilometres.
  static const double radiusKm = GeoSettings.defaultDiscoveryKm;

  static double _rad(double deg) => deg * (math.pi / 180.0);

  /// Great-circle distance between two WGS84 points, in kilometres.
  static double distanceKm(
    double lat1,
    double lon1,
    double lat2,
    double lon2,
  ) {
    final dLat = _rad(lat2 - lat1);
    final dLon = _rad(lon2 - lon1);
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_rad(lat1)) *
            math.cos(_rad(lat2)) *
            math.sin(dLon / 2) *
            math.sin(dLon / 2);
    return 2 * 6371.0 * math.asin(math.min(1, math.sqrt(a)));
  }

  /// Best-effort position from a set of free-text place names (a venue, a
  /// venue address or a town). Values like "Civil Lines, Balrampur" are matched
  /// against the known city centres one comma-separated part at a time, and
  /// unknown names fall back to the district centre so single-district content
  /// is never hidden just because its pin is missing.
  static LatLng namedPoint(Iterable<String?> names) {
    for (final raw in names) {
      final name = raw?.trim() ?? '';
      if (name.isEmpty) continue;
      for (final part in <String>[name, ...name.split(RegExp(r'[,\n]'))]) {
        final needle = part.trim().toLowerCase();
        if (needle.isEmpty) continue;
        for (final entry in MapConstants.cityCenters.entries) {
          final key = entry.key.toLowerCase();
          if (needle == key || needle.contains(key)) return entry.value;
        }
      }
    }
    return MapConstants.districtCenter;
  }

  /// Best-effort position of a listing: its own coordinates, else its town.
  static LatLng? pointOf(Map<String, dynamic> listing) {
    final lat = _toDouble(listing['latitude']);
    final lng = _toDouble(listing['longitude']);
    if (lat != null && lng != null) return LatLng(lat, lng);

    for (final key in const ['district', 'city', 'location']) {
      final name = listing[key]?.toString().trim() ?? '';
      if (name.isNotEmpty && MapConstants.cityCenters.containsKey(name)) {
        return MapConstants.cityCenters[name];
      }
    }
    return null;
  }

  /// Distance in km from [origin] to a listing, or null when it cannot be
  /// placed.
  static double? distanceTo(Map<String, dynamic> listing, PickedLocation origin) {
    final point = pointOf(listing);
    if (point == null) return null;
    return distanceKm(
      origin.latitude,
      origin.longitude,
      point.latitude,
      point.longitude,
    );
  }

  /// Keeps only listings within [radiusKm] of [origin]. With no [origin] the
  /// list is returned untouched, so "nearby mode" is invisible until the user
  /// actually picks a location.
  static List<dynamic> filter(
    Iterable<dynamic> listings,
    PickedLocation? origin, {
    double radiusKm = Nearby.radiusKm,
  }) {
    if (origin == null) return listings.toList();
    return listings.where((raw) {
      final distance = distanceTo(_asMap(raw), origin);
      return distance != null && distance <= radiusKm;
    }).toList();
  }

  static Map<String, dynamic> _asMap(dynamic raw) =>
      raw is Map<String, dynamic> ? raw : Map<String, dynamic>.from(raw as Map);

  static double? _toDouble(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString());
  }
}
