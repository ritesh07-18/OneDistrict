import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';

import 'package:onedistrict/app/app_navigator.dart';
import 'package:onedistrict/features/admin/screens/admin_web_portal.dart';
import 'package:onedistrict/app/widgets/force_update_gate.dart';
import 'package:onedistrict/app/widgets/notification_listener.dart';
import 'package:onedistrict/core/theme/app_theme.dart';
import 'package:onedistrict/core/widgets/app_background.dart';
import 'package:onedistrict/features/auth/providers/auth_provider.dart';
import 'package:onedistrict/features/grocery/providers/grocery_cart_provider.dart';
import 'package:onedistrict/features/location/providers/user_location_provider.dart';
import 'package:onedistrict/features/splash/screens/splash_screen.dart';
import 'package:onedistrict/l10n/language_provider.dart';

/// Root widget of the application.
///
/// Responsibilities are intentionally limited to wiring: the `MaterialApp`
/// theme, locale, navigator key and the two app-wide gates
/// ([ForceUpdateGate], [NotificationListenerWrapper]).
/// Bootstrap concerns (env loading, Supabase, Firebase) live in
/// `lib/main.dart`.
class OneDistrictApp extends StatelessWidget {
  const OneDistrictApp({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<LanguageProvider>(
      builder: (context, lang, child) {
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          navigatorKey: appNavigatorKey,
          title: 'OneDistrict',
          locale: lang.locale,
          supportedLocales: const [
            Locale('en'),
            Locale('hi'),
          ],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
            DefaultMaterialLocalizations.delegate,
            DefaultWidgetsLocalizations.delegate,
          ],
          // Light-only app: there is no dark theme, and the soothing
          // blue/white background is painted globally below.
          theme: appLightTheme(),
          themeMode: ThemeMode.light,
          builder: (context, child) => ForceUpdateGate(
            child: AppBackground(
              // No global width clamp - the desktop-adapted shell (side rail +
              // responsive content) lives in HomeScreen, so phones keep the
              // exact mobile UI while desktop web gets a full-width layout.
              child: child ?? const SizedBox.shrink(),
            ),
          ),
          // `/founders` (web only) boots straight into the founder console
          // instead of the consumer app. Mobile ignores this route entirely.
          home: NotificationListenerWrapper(
            child: kIsWeb && AdminWebPortal.isFoundersRoute()
                ? const AdminWebPortal()
                : const SplashScreen(),
          ),
        );
      },
    );
  }
}

/// Application-wide `ChangeNotifier` wiring.
///
/// Every provider the app injects is registered here. Note that
/// [GroceryCartProvider] is feature-scoped: it is registered at the root only
/// because the cart must survive navigation between grocery screens. If a
/// second long-lived feature ever needs one, prefer registering it at that
/// feature's shell instead of growing this list.
class AppProviders extends StatelessWidget {
  final Widget child;
  const AppProviders({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => LanguageProvider()),
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => GroceryCartProvider()),
        ChangeNotifierProvider(create: (_) => UserLocationProvider()),
      ],
      child: child,
    );
  }
}
