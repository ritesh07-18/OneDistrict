import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:onedistrict/features/location/constants/map_constants.dart';
import 'package:onedistrict/features/location/models/picked_location.dart';
import 'package:onedistrict/features/location/providers/user_location_provider.dart';
import 'package:onedistrict/features/location/screens/location_picker_screen.dart';
import 'package:onedistrict/features/location/services/device_location_service.dart';
import 'package:onedistrict/features/location/services/mapbox_geocoding_service.dart';
import 'package:onedistrict/l10n/language_provider.dart';
import 'package:onedistrict/core/widgets/one_district_three_dot_loader.dart';

/// Lets the user set or change their location: either their live GPS position
/// or any point chosen on the map. The result is written to
/// [UserLocationProvider] (and persisted) so every nearby listing feed reacts.
///
/// Safe to call from any screen. Returns once the user finishes or dismisses.
Future<void> showLocationSelector(BuildContext context) async {
  final provider = Provider.of<UserLocationProvider>(context, listen: false);
  final lang = Provider.of<LanguageProvider>(context, listen: false);
  final messenger = ScaffoldMessenger.of(context);

  final choice = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    builder: (sheetContext) {
      final scheme = Theme.of(sheetContext).colorScheme;
      return SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
              child: Row(
                children: [
                  const Icon(Icons.location_on, color: Color(0xFF2563EB)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          provider.hasLocation
                              ? provider.label
                              : lang.tr('choose_location'),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                          ),
                        ),
                        Text(
                          lang.trWith('within_km', {'km': '10'}),
                          style: TextStyle(
                            fontSize: 12.5,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            ListTile(
              leading: const Icon(Icons.my_location, color: Color(0xFF2563EB)),
              title: Text(lang.tr('use_my_location')),
              onTap: () => Navigator.pop(sheetContext, 'current'),
            ),
            ListTile(
              leading: const Icon(Icons.map_outlined, color: Color(0xFF2563EB)),
              title: Text(lang.tr('choose_on_map')),
              onTap: () => Navigator.pop(sheetContext, 'map'),
            ),
            if (provider.hasLocation)
              ListTile(
                leading: Icon(Icons.location_off_outlined, color: scheme.error),
                title: Text(lang.tr('clear_location')),
                onTap: () => Navigator.pop(sheetContext, 'clear'),
              ),
            const SizedBox(height: 4),
          ],
        ),
      );
    },
  );

  if (choice == null || !context.mounted) return;

  if (choice == 'clear') {
    await provider.clear();
    _toast(messenger, lang.tr('location_cleared'));
    return;
  }

  if (choice == 'map') {
    final result = await Navigator.of(context).push<PickedLocation>(
      MaterialPageRoute(
        builder: (_) => LocationPickerScreen(
          initialCenter:
              provider.location?.latLng ?? MapConstants.districtCenter,
          initialAddress: provider.location?.address,
        ),
      ),
    );
    if (result == null) return;
    await provider.setLocation(result);
    _showSetSnack(messenger, lang, result.address);
    return;
  }

  await _useCurrentLocation(context, provider, lang, messenger);
}

Future<void> _useCurrentLocation(
  BuildContext context,
  UserLocationProvider provider,
  LanguageProvider lang,
  ScaffoldMessengerState messenger,
) async {
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const Center(child: OneDistrictThreeDotLoader()),
  );

  final result = await DeviceLocationService.getCurrent();
  if (context.mounted) Navigator.of(context, rootNavigator: true).pop();

  if (!result.ok) {
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(duration: const Duration(seconds: 3), 
        content: Text(lang.tr(result.messageKey)),
        action: (result.status == CurrentLocationStatus.permissionDeniedForever)
            ? SnackBarAction(
                label: lang.tr('open_settings'),
                onPressed: DeviceLocationService.openSettings,
              )
            : null,
      ),
    );
    return;
  }

  final point = result.position!;
  final address = await MapboxGeocodingService.reverse(
    point.latitude,
    point.longitude,
  );
  if (!context.mounted) return;

  await provider.setLocation(
    PickedLocation(
      latitude: point.latitude,
      longitude: point.longitude,
      address: address ?? '',
    ),
  );
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(duration: const Duration(seconds: 3), 
      content: Text(
        (address != null && address.isNotEmpty)
            ? '${lang.tr('location_set')}: $address'
            : lang.tr('location_set'),
      ),
    ),
  );
}

void _toast(ScaffoldMessengerState messenger, String text) {
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(SnackBar(duration: const Duration(seconds: 3), content: Text(text)));
}

void _showSetSnack(
  ScaffoldMessengerState messenger,
  LanguageProvider lang,
  String address,
) {
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(duration: const Duration(seconds: 3), 
      content: Text(
        address.isNotEmpty
            ? '${lang.tr('location_set')}: $address'
            : lang.tr('location_set'),
      ),
    ),
  );
}
