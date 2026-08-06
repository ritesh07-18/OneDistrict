import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:firebase_core/firebase_core.dart';
import 'core/services/fcm_service.dart';
import 'core/services/update_service.dart';
import 'features/update/force_update_screen.dart';
import 'features/update/update_dialog.dart';
import 'supabase_config.dart';
import 'features/splash/splash_screen.dart';
import 'package:provider/provider.dart';
import 'language_provider.dart';
import 'auth_provider.dart';
import 'core/widgets/app_background.dart';
import 'core/services/notification_service_app.dart';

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

  // Defer Firebase/FCM setup until after the first frame so the splash
  // renders immediately instead of waiting on native init + permission prompts.
  WidgetsBinding.instance.addPostFrameCallback((_) {
    _initFirebaseNotifications();
  });
}

Future<void> _initFirebaseNotifications() async {
  try {
    await Firebase.initializeApp();
    await FCMService.initialize();
  } catch (e) {
    debugPrint('Firebase/FCM init failed: $e');
  }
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
/// foreground. If an update is forced (min version / force flag in the
/// Supabase `app_updates` table), the whole app is replaced with a blocking
/// update screen. Optional updates are shown once per session as a dialog.
class ForceUpdateGate extends StatefulWidget {
  final Widget child;
  const ForceUpdateGate({super.key, required this.child});

  @override
  State<ForceUpdateGate> createState() => _ForceUpdateGateState();
}

class _ForceUpdateGateState extends State<ForceUpdateGate>
    with WidgetsBindingObserver {
  bool _forceBlocked = false;
  bool _optionalShown = false;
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

    if (result.status == UpdateStatus.optional && !_optionalShown) {
      _optionalShown = true;
      showUpdateDialog(context, result.info);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_forceBlocked && _blockedInfo != null) {
      return ForceUpdateScreen(info: _blockedInfo!);
    }
    return widget.child;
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
          builder: (context, child) =>
              AppBackground(child: child ?? const SizedBox.shrink()),
          home: ForceUpdateGate(
            child: NotificationListenerWrapper(child: const SplashScreen()),
          ),
        );
      },
    );
  }
}
