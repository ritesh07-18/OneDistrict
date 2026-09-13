import 'package:flutter/material.dart';
import 'dart:async';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:firebase_core/firebase_core.dart';
import 'core/services/fcm_service.dart';
import 'core/services/update_service.dart';
import 'features/update/force_update_screen.dart';
import 'supabase_config.dart';
import 'features/splash/splash_screen.dart';
import 'package:provider/provider.dart';
import 'language_provider.dart';
import 'auth_provider.dart';
import 'core/widgets/app_background.dart';
import 'core/theme/app_theme.dart';
import 'core/services/notification_service_app.dart';
import 'core/services/auto_notification_service.dart';
import 'features/grocery/cart_provider.dart';

final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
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

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => LanguageProvider()),
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => GroceryCartProvider()),
      ],
      child: const OneDistrictApp(),
    ),
  );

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

class NotificationListenerWrapper extends StatefulWidget {
  final Widget child;
  const NotificationListenerWrapper({super.key, required this.child});

  @override
  State<NotificationListenerWrapper> createState() => _NotificationListenerWrapperState();
}

class _NotificationListenerWrapperState extends State<NotificationListenerWrapper> {
  StreamSubscription<AuthState>? _authSub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      NotificationServiceApp.startListening(context);
      NotificationServiceApp.startGroceryListening(context);
    });
    _authSub = Supabase.instance.client.auth.onAuthStateChange.listen((state) {
      if (!mounted) return;
      if (state.event == AuthChangeEvent.signedIn ||
          state.event == AuthChangeEvent.tokenRefreshed ||
          state.event == AuthChangeEvent.initialSession) {
        NotificationServiceApp.startGroceryListening(context);
      } else if (state.event == AuthChangeEvent.signedOut) {
        NotificationServiceApp.stopGroceryListening();
      }
    });
  }

  @override
  void dispose() {
    _authSub?.cancel();
    NotificationServiceApp.stopListening();
    NotificationServiceApp.stopGroceryListening();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Checks for app updates on startup and every time the app returns to the
/// foreground. Whenever a newer version is available on the store, a blocking
/// update screen is shown as an overlay ON TOP of the whole app. The app
/// (including the auth session and navigator) stays mounted underneath, so the
/// user is never logged out — they just can't use the app until they update.
class ForceUpdateGate extends StatefulWidget {
  final Widget child;
  const ForceUpdateGate({super.key, required this.child});

  @override
  State<ForceUpdateGate> createState() => _ForceUpdateGateState();
}

class _ForceUpdateGateState extends State<ForceUpdateGate>
    with WidgetsBindingObserver {
  bool _forceBlocked = false;
  UpdateInfo? _blockedInfo;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _check();
    }
  }

  Future<void> _check() async {
    // The web can't force a store update the way the installed app does —
    // web users always get the latest deployed version on reload.
    if (kIsWeb) return;
    final result = await UpdateService.checkForUpdate();
    if (!mounted) return;

    if (result.status == UpdateStatus.force) {
      if (!_forceBlocked) {
        setState(() {
          _forceBlocked = true;
          _blockedInfo = result.info;
        });
      }
      return;
    }

    if (_forceBlocked) {
      setState(() {
        _forceBlocked = false;
        _blockedInfo = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        widget.child,
        if (_forceBlocked && _blockedInfo != null)
          ForceUpdateScreen(info: _blockedInfo!),
      ],
    );
  }
}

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
          theme: appLightTheme(),
          darkTheme: appDarkTheme(),
          themeMode: ThemeMode.system,
          builder: (context, child) => ForceUpdateGate(
            child: AppBackground(
              // No global width clamp — the desktop-adapted shell (side rail +
              // responsive content) lives in HomeScreen, so phones keep the
              // exact mobile UI while desktop web gets a full-width layout.
              child: child ?? const SizedBox.shrink(),
            ),
          ),
          home: NotificationListenerWrapper(child: const SplashScreen()),
        );
      },
    );
  }
}
