import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:onedistrict/features/location/models/picked_location.dart';

/// The user's currently-selected location.
///
/// Set from the home top bar (current GPS or a point chosen on the map). It is
/// persisted to [SharedPreferences] so the choice survives restarts and drives
/// "nearby" filtering everywhere. Registered at the app root in `AppProviders`.
class UserLocationProvider extends ChangeNotifier {
  static const _kLat = 'user_location_lat';
  static const _kLng = 'user_location_lng';
  static const _kAddress = 'user_location_address';

  PickedLocation? _location;
  bool _loaded = false;

  UserLocationProvider() {
    _restore();
  }

  PickedLocation? get location => _location;
  bool get hasLocation => _location != null;

  /// True once the persisted value has been read (or found absent).
  bool get loaded => _loaded;

  /// Reverse-geocoded address of the selected location, or empty.
  String get label => _location?.address ?? '';

  Future<void> _restore() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final lat = prefs.getDouble(_kLat);
      final lng = prefs.getDouble(_kLng);
      if (lat != null && lng != null) {
        _location = PickedLocation(
          latitude: lat,
          longitude: lng,
          address: prefs.getString(_kAddress) ?? '',
        );
      }
    } catch (e) {
      debugPrint('UserLocationProvider restore failed: $e');
    }
    _loaded = true;
    notifyListeners();
  }

  Future<void> setLocation(PickedLocation? value) async {
    _location = value;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      if (value == null) {
        await prefs.remove(_kLat);
        await prefs.remove(_kLng);
        await prefs.remove(_kAddress);
      } else {
        await prefs.setDouble(_kLat, value.latitude);
        await prefs.setDouble(_kLng, value.longitude);
        await prefs.setString(_kAddress, value.address);
      }
    } catch (e) {
      debugPrint('UserLocationProvider save failed: $e');
    }
  }

  Future<void> clear() => setLocation(null);
}
