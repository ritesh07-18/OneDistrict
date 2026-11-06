import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:onedistrict/config/google_maps_config.dart';
import 'package:onedistrict/features/location/constants/map_constants.dart';

class GeocodeResult {
  final String placeName;
  final LatLng point;

  const GeocodeResult({required this.placeName, required this.point});
}

class GoogleGeocodingService {
  GoogleGeocodingService._();

  static const String _base = 'https://maps.googleapis.com/maps/api/geocode/json';
  static const Duration _timeout = Duration(seconds: 8);
  static String get _apiKey => googleMapsApiKey;

  static Future<List<GeocodeResult>> search(
    String query, {
    LatLng? proximity,
  }) async {
    final q = query.trim();
    if (q.isEmpty) return [];

    final params = <String, String>{
      'address': '$q, Balrampur, Uttar Pradesh, India',
      'key': _apiKey,
    };
    final uri = Uri.parse(_base).replace(queryParameters: params);

    try {
      final response = await http.get(uri).timeout(_timeout);
      if (response.statusCode != 200) return [];
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      if (data['status'] != 'OK') return [];
      final results = data['results'] as List<dynamic>? ?? [];
      
      final list = <GeocodeResult>[];
      for (final r in results) {
        final address = r['formatted_address'] as String? ?? '';
        final geometry = r['geometry'] as Map<String, dynamic>?;
        final location = geometry?['location'] as Map<String, dynamic>?;
        if (location != null) {
          final lat = (location['lat'] as num?)?.toDouble() ?? 0.0;
          final lng = (location['lng'] as num?)?.toDouble() ?? 0.0;
          list.add(GeocodeResult(placeName: address, point: LatLng(lat, lng)));
        }
      }
      return list;
    } catch (e) {
      debugPrint('GOOGLE GEOCODE ERROR: $e');
      return [];
    }
  }

  static Future<String?> reverse(double lat, double lng) async {
    final params = <String, String>{
      'latlng': '$lat,$lng',
      'key': _apiKey,
    };
    final uri = Uri.parse(_base).replace(queryParameters: params);

    try {
      final response = await http.get(uri).timeout(_timeout);
      if (response.statusCode != 200) return null;
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      if (data['status'] != 'OK') return null;
      final results = data['results'] as List<dynamic>? ?? [];
      if (results.isNotEmpty) {
        return results.first['formatted_address'] as String?;
      }
      return null;
    } catch (e) {
      debugPrint('GOOGLE REVERSE GEOCODE ERROR: $e');
      return null;
    }
  }

  static Future<GeocodeResult?> resolve(
    String query, {
    LatLng? proximity,
  }) async {
    final raw = query.trim();
    if (raw.isEmpty) return null;
    final hits = await search(raw, proximity: proximity);
    if (hits.isNotEmpty) {
      return hits.first;
    }
    return null;
  }
}
