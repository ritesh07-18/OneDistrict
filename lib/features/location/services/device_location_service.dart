import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

/// What happened when the app asked for the device's current position.
enum CurrentLocationStatus {
  success,
  serviceDisabled,
  permissionDenied,
  permissionDeniedForever,
  error,
}

/// Result of [DeviceLocationService.getCurrent].
///
/// Carries a translatable [messageKey] so callers never hardcode UI copy.
class CurrentLocationResult {
  final CurrentLocationStatus status;
  final LatLng? position;

  const CurrentLocationResult(this.status, [this.position]);

  bool get ok =>
      status == CurrentLocationStatus.success && position != null;

  String get messageKey => switch (status) {
        CurrentLocationStatus.serviceDisabled => 'location_service_disabled',
        CurrentLocationStatus.permissionDenied => 'location_permission_denied',
        CurrentLocationStatus.permissionDeniedForever =>
          'location_permission_denied_forever',
        CurrentLocationStatus.error => 'location_failed',
        CurrentLocationStatus.success => '',
      };
}

/// Thin wrapper over `geolocator` for the single "use my current location"
/// flow.
///
/// Every failure path returns a [CurrentLocationResult] instead of throwing,
/// so the picker can show a friendly message and keep working.
class DeviceLocationService {
  DeviceLocationService._();

  static const Duration _timeout = Duration(seconds: 20);

  static Future<CurrentLocationResult> getCurrent() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return const CurrentLocationResult(
          CurrentLocationStatus.serviceDisabled,
        );
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied) {
        return const CurrentLocationResult(
          CurrentLocationStatus.permissionDenied,
        );
      }
      if (permission == LocationPermission.deniedForever) {
        return const CurrentLocationResult(
          CurrentLocationStatus.permissionDeniedForever,
        );
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings:
            const LocationSettings(accuracy: LocationAccuracy.high),
      ).timeout(_timeout);

      return CurrentLocationResult(
        CurrentLocationStatus.success,
        LatLng(position.latitude, position.longitude),
      );
    } catch (e) {
      debugPrint('GEOLOCATOR ERROR: $e');
      return const CurrentLocationResult(CurrentLocationStatus.error);
    }
  }

  /// Opens the app's permission settings (unsupported on web).
  static Future<void> openSettings() async {
    if (kIsWeb) return;
    await Geolocator.openAppSettings();
  }

  /// Opens the OS location-services settings (unsupported on web).
  static Future<void> openLocationSettings() async {
    if (kIsWeb) return;
    await Geolocator.openLocationSettings();
  }
}
