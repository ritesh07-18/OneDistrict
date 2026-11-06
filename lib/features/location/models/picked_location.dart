import 'package:google_maps_flutter/google_maps_flutter.dart';

/// Result of the location picker: a coordinate plus a human-readable address.
///
/// Kept intentionally tiny and immutable so it can be passed back from the
/// picker screen via `Navigator.pop`.
class PickedLocation {
  final double latitude;
  final double longitude;

  /// Reverse-geocoded address/place name. May be empty when the geocoder is
  /// unreachable — the coordinate is still valid.
  final String address;

  const PickedLocation({
    required this.latitude,
    required this.longitude,
    this.address = '',
  });

  LatLng get latLng => LatLng(latitude, longitude);

  @override
  String toString() =>
      'PickedLocation($latitude, $longitude, "$address")';
}
