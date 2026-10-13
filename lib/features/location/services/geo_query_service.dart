import 'package:supabase_flutter/supabase_flutter.dart';

/// A supported city / locality with a centre coordinate.
class GeoPlace {
  final int id;
  final String name;
  final String kind;
  final String district;
  final double latitude;
  final double longitude;
  final bool isActive;

  const GeoPlace({
    required this.id,
    required this.name,
    required this.kind,
    required this.district,
    required this.latitude,
    required this.longitude,
    required this.isActive,
  });

  factory GeoPlace.fromMap(Map<String, dynamic> map) => GeoPlace(
        id: (map['id'] as num?)?.toInt() ?? 0,
        name: map['name']?.toString() ?? '',
        kind: map['kind']?.toString() ?? 'city',
        district: map['district']?.toString() ?? '',
        latitude: (map['latitude'] as num?)?.toDouble() ?? 0,
        longitude: (map['longitude'] as num?)?.toDouble() ?? 0,
        isActive: map['is_active'] != false,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'kind': kind,
        'district': district,
        'latitude': latitude,
        'longitude': longitude,
        'is_active': isActive,
      };
}

/// Centralised read/write access to the location platform's server data.
///
/// Every query goes through a SECURITY DEFINER RPC or a RLS-protected table,
/// so the client never needs elevated credentials. This is the single place
/// screens talk to for radius / bounds / place / setting data.
class GeoQueryService {
  GeoQueryService._();

  static SupabaseClient get _client => Supabase.instance.client;

  /// Supported cities / localities, sorted for display.
  static Future<List<GeoPlace>> fetchPlaces({bool activeOnly = true}) async {
    var query = _client.from('places').select();
    if (activeOnly) query = query.eq('is_active', true);
    final data = await query.order('name', ascending: true);
    return data
        .map((e) => GeoPlace.fromMap(Map<String, dynamic>.from(e)))
        .toList();
  }

  /// Raw geo settings rows keyed by setting key.
  static Future<Map<String, dynamic>> fetchSettings() async {
    final data = await _client.from('geo_settings').select();
    return {
      for (final row in data)
        row['key']?.toString() ?? '': row['value'],
    };
  }

  // ------------------------------------------------------------------
  // ADMIN
  // ------------------------------------------------------------------

  static Future<Map<String, dynamic>> overview() async {
    final res = await _client.rpc('admin_geo_overview');
    return res is Map ? Map<String, dynamic>.from(res) : {};
  }

  static Future<Map<String, dynamic>> setListingLocation(
    int listingId, {
    double? latitude,
    double? longitude,
    String? address,
  }) async {
    final res = await _client.rpc('admin_set_listing_location', params: {
      'p_listing_id': listingId,
      'p_latitude': latitude,
      'p_longitude': longitude,
      'p_address': address,
    });
    return res is Map ? Map<String, dynamic>.from(res) : {};
  }

  static Future<Map<String, dynamic>> upsertPlace({
    int? id,
    required String name,
    String kind = 'city',
    String? district,
    required double latitude,
    required double longitude,
    bool isActive = true,
  }) async {
    final res = await _client.rpc('admin_upsert_place', params: {
      'p_id': id,
      'p_name': name,
      'p_kind': kind,
      'p_district': (district == null || district.isEmpty) ? null : district,
      'p_latitude': latitude,
      'p_longitude': longitude,
      'p_is_active': isActive,
    });
    return res is Map ? Map<String, dynamic>.from(res) : {};
  }

  static Future<bool> deletePlace(int id) async {
    final res = await _client.rpc('admin_delete_place', params: {'p_id': id});
    return res == true;
  }

  static Future<void> saveSetting(String key, dynamic value) async {
    await _client.rpc('admin_save_geo_setting', params: {
      'p_key': key,
      'p_value': value,
    });
  }
}
