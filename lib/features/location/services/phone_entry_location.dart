import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:onedistrict/core/widgets/hover_toast.dart';
import 'package:onedistrict/features/location/models/picked_location.dart';
import 'package:onedistrict/features/location/providers/user_location_provider.dart';
import 'package:onedistrict/features/location/services/device_location_service.dart';
import 'package:onedistrict/features/location/services/mapbox_geocoding_service.dart';
import 'package:onedistrict/l10n/language_provider.dart';

/// Asks for location permission and pins the device's position the moment a
/// phone number has been typed on the login / sign-up screen.
///
/// Contract with the auth flow:
///  * fires once per screen — the caller passes a latch that is only flipped
///    after the first ten digits;
///  * returns immediately when a location is already known, so a returning
///    user is never asked again;
///  * never blocks: a denial, disabled location services or a timeout only
///    raises a hover toast with a "Settings" shortcut and the caller carries
///    on with logging in / signing up.
Future<void> requestLocationOnPhoneEntry(BuildContext context) async {
  if (!context.mounted) return;
  final location = Provider.of<UserLocationProvider>(context, listen: false);
  if (location.hasLocation) return;

  final result = await DeviceLocationService.getCurrent();

  if (!result.ok || result.position == null) {
    if (!context.mounted) return;
    _reportFailure(context, result);
    return;
  }

  // Reverse-geocode best effort: the coordinate is still saved when the
  // geocoder is unreachable, so an empty label is not fatal.
  final point = result.position!;
  String address = '';
  try {
    address =
        await MapboxGeocodingService.reverse(point.latitude, point.longitude) ??
            '';
  } catch (_) {
    address = '';
  }
  if (!context.mounted) return;

  await location.setLocation(
    PickedLocation(
      latitude: point.latitude,
      longitude: point.longitude,
      address: address,
    ),
  );
}

/// Surfaces why the location could not be fixed, with a shortcut into the
/// relevant settings page where one exists.
void _reportFailure(BuildContext context, CurrentLocationResult result) {
  if (!context.mounted) return;
  final tr = Provider.of<LanguageProvider>(context, listen: false).tr;
  final openSettings = switch (result.status) {
    CurrentLocationStatus.serviceDisabled =>
      DeviceLocationService.openLocationSettings,
    CurrentLocationStatus.permissionDeniedForever =>
      DeviceLocationService.openSettings,
    _ => null,
  };

  HoverToast.show(
    context,
    title: tr(result.messageKey),
    icon: Icons.location_off_outlined,
    accent: const Color(0xFFF59E0B),
    duration: const Duration(seconds: 6),
    onTap: openSettings,
    actionLabel: openSettings != null ? tr('open_settings') : null,
  );
}
