/// Centralised radius configuration for location-based discovery.
///
/// A radius around a point is deliberately NOT treated as the boundary of a
/// city, and each feature type may have its own default. These are data, not
/// hard-coded per screen, so admin "Map Settings" (Stage 2) can tune them
/// without touching widgets.
library;

class GeoRadiusTier {
  const GeoRadiusTier(this.key, this.km);

  /// Translation key / stable id, e.g. `nearby`.
  final String key;

  /// Radius in kilometres. `null` means "no radius - all locations".
  final double? km;
}

class GeoSettings {
  GeoSettings._();

  /// Hard ceiling for user-facing discovery, in km.
  ///
  /// Delivery/service zones are separate numbers owned by each store and are
  /// deliberately NOT capped here.
  static const double maxDiscoveryKm = 10;

  /// Default discovery radius when a feature has no specific value.
  static const double defaultDiscoveryKm = 10;

  /// All supported tiers. Tiers above [maxDiscoveryKm] stay defined so raising
  /// the cap later needs no code change - [exposedTiers] just stops hiding them.
  static const List<GeoRadiusTier> tiers = [
    GeoRadiusTier('nearby', 5),
    GeoRadiusTier('local', 10),
    GeoRadiusTier('around_city', 15),
    GeoRadiusTier('nearby_districts', 30),
    GeoRadiusTier('wide', 50),
    GeoRadiusTier('all', null),
  ];

  /// The tiers currently offered in the UI, respecting [maxDiscoveryKm].
  static List<GeoRadiusTier> get exposedTiers =>
      tiers.where((t) => t.km == null || t.km! <= maxDiscoveryKm).toList();

  /// Per-feature default radius (km), keyed by listing `type`.
  static const Map<String, double> categoryDefaults = {
    'Vehicle': 10,
    'Property': 10,
    'Service': 10,
    'Business': 10,
    'Grocery': 5,
    'Event': 10,
  };

  /// Default radius for a listing [type], clamped to [maxDiscoveryKm].
  static double radiusForType(String? type) {
    final value = categoryDefaults[type] ?? defaultDiscoveryKm;
    return value > maxDiscoveryKm ? maxDiscoveryKm : value;
  }

  /// Convenience defaults for feature-specific discovery.
  static double get defaultRadiusForGrocery => radiusForType('Grocery');
  static double get defaultRadiusForEvent => radiusForType('Event');
  static double get defaultRadiusForListing => defaultDiscoveryKm;
}

