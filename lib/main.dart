import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:app_links/app_links.dart';
import 'core/services/fcm_service.dart';
import 'core/services/update_service.dart';
import 'features/update/force_update_screen.dart';
import 'features/listings/listing_details_screen.dart';
import 'supabase_config.dart';
import 'features/splash/splash_screen.dart';
import 'package:provider/provider.dart';
import 'language_provider.dart';
import 'auth_provider.dart';
import 'core/widgets/app_background.dart';
import 'core/services/notification_service_app.dart';
import 'core/services/auto_notification_service.dart';

/// Global navigator so deep links (shared listing links) can open screens
/// from anywhere, including before the app finishes starting up.
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await dotenv.load();

  await Supabase.initialize(
    url: supabaseUrl,
    anonKey: supabaseAnonKey,
  );

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => LanguageProvider()),
        ChangeNotifierProvider(create: (_) => AuthProvider()),
      ],
      child: const OneDistrictApp(),
    ),
  );

  // Defer Firebase/FCM setup and deep-link listening until after the first
  // frame so the splash renders immediately.
  WidgetsBinding.instance.addPostFrameCallback((_) {
    _initFirebaseNotifications();
    _initDeepLinks();
  });
}

Future<void> _initFirebaseNotifications() async {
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

void _initDeepLinks() {
  final appLinks = AppLinks();
  try {
    appLinks.getInitialLink().then((initial) {
      if (initial != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _openDeepLink(initial);
        });
      }
    });
    appLinks.uriLinkStream.listen(_openDeepLink);
  } catch (e) {
    debugPrint('Deeplink init failed: $e');
  }
}

Future<void> _openDeepLink(Uri uri) async {
  final id = _listingIdFromUri(uri);
  if (id == null) return;
  final navigator = navigatorKey.currentState;
  if (navigator == null) return;
  try {
    final data = await Supabase.instance.client
        .from('listings')
        .select()
        .eq('id', id)
        .maybeSingle();
    if (data == null) return;
    navigator.push(
      MaterialPageRoute(
        builder: (_) => ListingDetailsScreen(listing: data),
      ),
    );
  } catch (e) {
    debugPrint('Deeplink open failed: $e');
  }
}

/// Extracts the numeric listing id from either supported share-link form:
///   `https://onedistrict.in/l/<id>`   (App Link -> Play Store if not installed)
///   `onedistrict://listing/<id>`      (custom scheme fallback)
String? _listingIdFromUri(Uri uri) {
  if (uri.scheme == 'https' &&
      uri.host == 'onedistrict.in' &&
      uri.path.startsWith('/l/')) {
    final parts = uri.path.split('/');
    if (parts.length >= 3 && parts[2].isNotEmpty) {
      return int.tryParse(parts[2])?.toString();
    }
  }
  if (uri.scheme == 'onedistrict' &&
      uri.host == 'listing' &&
      uri.pathSegments.isNotEmpty) {
    return int.tryParse(uri.pathSegments.first)?.toString();
  }
  return null;
}

class NotificationListenerWrapper extends StatefulWidget {
  final Widget child;
  const NotificationListenerWrapper({super.key, required this.child});

  @override
  State<NotificationListenerWrapper> createState() => _NotificationListenerWrapperState();
}

class _NotificationListenerWrapperState extends State<NotificationListenerWrapper> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      NotificationServiceApp.startListening(context);
    });
  }

  @override
  void dispose() {
    NotificationServiceApp.stopListening();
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
          title: 'OneDistrict',
          navigatorKey: navigatorKey,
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
          theme: ThemeData(
            useMaterial3: true,
            colorSchemeSeed: const Color(0xFF2563EB),
            scaffoldBackgroundColor: Colors.transparent,
          ),
          darkTheme: ThemeData(
            useMaterial3: true,
            colorSchemeSeed: const Color(0xFF2563EB),
            brightness: Brightness.dark,
            scaffoldBackgroundColor: Colors.transparent,
          ),
          themeMode: ThemeMode.system,
          builder: (context, child) => ForceUpdateGate(
            child: AppBackground(child: child ?? const SizedBox.shrink()),
          ),
          home: NotificationListenerWrapper(child: const SplashScreen()),
        );
      },
    );
  }
}
