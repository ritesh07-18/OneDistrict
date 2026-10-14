import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:onedistrict/app/app.dart';
import 'package:onedistrict/app/app_navigator.dart';
import 'package:onedistrict/config/supabase_config.dart';
import 'package:onedistrict/core/services/auto_notification_service.dart';
import 'package:onedistrict/core/services/fcm_service.dart';
import 'package:onedistrict/core/utils/web_url.dart';

/// Application bootstrap.
///
/// This file deliberately contains ONLY start-up sequencing. Everything about
/// *how the app looks or behaves* lives under `lib/app/` and `lib/features/`.
///
/// Order of operations:
///   1. load configuration (`.env` on mobile, `--dart-define` on web)
///   2. initialise Supabase
///   3. hand the navigator key to FCM so taps can route
///   4. `runApp` with the provider tree from [AppProviders]
///   5. defer Firebase/FCM until after the first frame so the splash renders
///      immediately instead of blocking on native init + permission prompts
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // On web, use path-based URLs (`/grocery`, `/listing/12`) instead of hash
  // URLs so each page has a clean, shareable, refreshable address. No-op on
  // mobile/desktop.
  configureWebUrlStrategy();

  // Web reads Supabase config from compile-time --dart-define, because static
  // hosts (Hostinger) block serving a bundled .env asset (HTTP 403). On mobile
  // the values come from the .env asset as before.
  if (!kIsWeb) {
    try {
      await dotenv.load();
    } catch (e, st) {
      // ignore: avoid_print
      print('ONEDISTRICT env load failed: $e\n$st');
    }
  }

  try {
    await Supabase.initialize(
      url: supabaseUrl,
      anonKey: supabaseAnonKey,
    );
  } catch (e, st) {
    // ignore: avoid_print
    print('ONEDISTRICT supabase init failed: $e\n$st');
  }

  FCMService.navigatorKey = appNavigatorKey;

  runApp(const AppProviders(child: OneDistrictApp()));

  // Defer Firebase/FCM setup until after the first frame so the splash
  // renders immediately instead of waiting on native init + permission prompts.
  WidgetsBinding.instance.addPostFrameCallback((_) {
    _initFirebaseNotifications();
  });
}

Future<void> _initFirebaseNotifications() async {
  // Push/local notifications are not available on the web build (no Firebase
  // web config / service worker). Keep the web app lean and skip it entirely.
  if (kIsWeb) return;
  try {
    await Firebase.initializeApp();
    await FCMService.initialize();
  } catch (e) {
    debugPrint('Firebase/FCM init failed: $e');
  }

  // Schedule local daily notifications as a fallback for server-side push.
  try {
    await AutoNotificationService.scheduleDaily();
  } catch (e) {
    debugPrint('Auto-notification scheduling failed: $e');
  }
}
