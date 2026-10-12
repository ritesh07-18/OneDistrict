import 'package:flutter/foundation.dart';
import 'package:onedistrict/features/location/models/picked_location.dart';

/// The user's currently-selected location for this app session.
///
/// Set from the home top bar ("use my current location"). Holds the value in
/// memory only — nothing is persisted — so nearby/location-aware features can
/// read a single source of truth. Registered at the app root in `AppProviders`.
class UserLocationProvider extends ChangeNotifier {
  PickedLocation? _location;

  PickedLocation? get location => _location;
  bool get hasLocation => _location != null;

  /// Reverse-geocoded address of the selected location, or empty.
  String get label => _location?.address ?? '';

  void setLocation(PickedLocation? value) {
    _location = value;
    notifyListeners();
  }

  void clear() => setLocation(null);
}
