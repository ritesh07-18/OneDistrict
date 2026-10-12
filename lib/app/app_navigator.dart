import 'package:flutter/widgets.dart';

/// The single application-wide [NavigatorState].
///
/// Navigation in OneDistrict is imperative (`Navigator.push` with a
/// `MaterialPageRoute` built at the call site) - there is no named-route table.
/// That means background code with no `BuildContext` - push notification taps,
/// realtime snackbars - still needs a way to reach the navigator, which is what
/// this key provides.
///
/// Assigned to `MaterialApp.navigatorKey` in `OneDistrictApp` and handed to
/// `FCMService.navigatorKey` during bootstrap.
final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();
