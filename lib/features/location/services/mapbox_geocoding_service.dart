import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:onedistrict/config/mapbox_config.dart';
import 'package:onedistrict/features/location/constants/map_constants.dart';

/// One forward-geocoding hit (a typed search result).
class GeocodeResult {
  final String placeName;
  final LatLng point;

  const GeocodeResult({required this.placeName, required this.point});
}

/// Thin wrapper over the Mapbox Geocoding API v5.
///
/// Two calls are used by the picker:
///  * [search] — turn a typed phrase into a list of candidate places;
///  * [reverse] — turn a tapped coordinate into an address.
///
/// Both fail soft (empty list / `null`) so a geocoder outage never blocks
/// picking a point — the coordinate is what actually gets stored.
class MapboxGeocodingService {
  MapboxGeocodingService._();

  static const String _base =
      'https://api.mapbox.com/geocoding/v5/mapbox.places';
  static const Duration _timeout = Duration(seconds: 8);

  /// District bounding box (minLon,minLat,maxLon,maxLat) with a small margin.
  ///
  /// Mapbox's `proximity` only re-ranks results — it does not bound them — so
  /// a query like "Station Road" can legitimately match a place 500 km away.
  /// The bbox restricts the candidate set to Balrampur district itself.
  static const String _districtBBox =
      '81.65,26.65,83.10,28.10'; // district ± ~0.15° margin

  static Future<List<GeocodeResult>> search(
    String query, {
    LatLng? proximity,
  }) async {
    final q = query.trim();
    if (q.isEmpty || !hasMapboxToken) return [];

    final params = <String, String>{
      'access_token': mapboxAccessToken,
      'country': 'in',
      'bbox': _districtBBox,
      'limit': '5',
      'language': 'en',
      if (proximity != null)
        'proximity': '${proximity.longitude},${proximity.latitude}',
    };
    final uri = Uri.parse(
      '$_base/${Uri.encodeComponent(q)}.json',
    ).replace(queryParameters: params);

    return _features(uri);
  }

  /// Words Indian addresses use to describe a landmark *relative* to a spot
  /// ("beside CMS School", "near the bus stand"). They confuse a forward
  /// geocoder, so they are stripped before resolving a listing's address.
  static final RegExp _relativeWords = RegExp(
    r'\b(?:near|nearby|near by|beside|besides|adjacent to|next to|'
    r'close to|near to|opposite to|opposite|opp|behind|in front of|'
    r'outside|inside|around)\b',
    caseSensitive: false,
  );

  /// Best-effort cleanup so "beside CMS School" geocodes to "CMS School".
  static String cleanLandmarkQuery(String query) {
    var q = query.replaceAll(_relativeWords, ' ');
    q = q.replaceAll(RegExp(r'\s+'), ' ').trim();
    return q.replaceAll(RegExp(r'^[\s,;:\-]+|[\s,;:\-]+$'), '').trim();
  }

  /// Resolve a listing's free-text address to the nearest real place.
  ///
  /// Returns the closest geocoder match *inside Balrampur district* (biased
  /// towards [proximity] when given) so callers can drop a pin / open
  /// directions, or `null` when nothing matches inside the district. Tries
  /// the cleaned phrase first, then the raw input. Out-of-district hits are
  /// discarded — a far-away pin is worse than no pin (address-only
  /// directions still work).
  static Future<GeocodeResult?> resolve(
    String query, {
    LatLng? proximity,
  }) async {
    final raw = query.trim();
    if (raw.isEmpty) return null;
    final cleaned = cleanLandmarkQuery(raw);

    if (cleaned.isNotEmpty) {
      final hits = await search(cleaned, proximity: proximity);
      final inDistrict = hits
          .where((h) =>
              MapConstants.withinDistrict(h.point.latitude, h.point.longitude))
          .toList();
      if (inDistrict.isNotEmpty) return inDistrict.first;
    }
    if (cleaned.toLowerCase() != raw.toLowerCase()) {
      final hits = await search(raw, proximity: proximity);
      final inDistrict = hits
          .where((h) =>
              MapConstants.withinDistrict(h.point.latitude, h.point.longitude))
          .toList();
      if (inDistrict.isNotEmpty) return inDistrict.first;
    }
    return null;
  }

  static Future<String?> reverse(double latitude, double longitude) async {
    if (!hasMapboxToken) return null;

    final uri = Uri.parse(
      '$_base/$longitude,$latitude.json',
    ).replace(queryParameters: {
      'access_token': mapboxAccessToken,
      'limit': '1',
      'language': 'en',
    });

    final results = await _features(uri);
    if (results.isEmpty) return null;
    return results.first.placeName;
  }

  static Future<List<GeocodeResult>> _features(Uri uri) async {
    try {
      final response = await http.get(uri).timeout(_timeout);
      if (response.statusCode != 200) {
        debugPrint('MAPBOX GEOCODE ${response.statusCode}: ${response.body}');
        return [];
      }
      final decoded = jsonDecode(response.body);
      if (decoded is! Map) return [];
      final features = decoded['features'];
      if (features is! List) return [];

      final results = <GeocodeResult>[];
      for (final feature in features) {
        if (feature is! Map) continue;
        final center = feature['center'];
        if (center is! List || center.length < 2) continue;
        final lng = (center[0] as num?)?.toDouble();
        final lat = (center[1] as num?)?.toDouble();
        if (lat == null || lng == null) continue;
        final name = (feature['place_name'] ?? feature['text'] ?? '')
            .toString()
            .trim();
        if (name.isEmpty) continue;
        results.add(GeocodeResult(
          placeName: name,
          point: LatLng(lat, lng),
        ));
      }
      return results;
    } catch (e) {
      debugPrint('MAPBOX GEOCODE ERROR: $e');
      return [];
    }
  }

  /// Convenience for callers that only need the district centre.
  static LatLng get defaultSearchCenter => MapConstants.districtCenter;
}
