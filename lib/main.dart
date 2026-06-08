import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'supabase_config.dart';
import 'features/auth/login_screen.dart';
import 'features/home/home_screen.dart';
import 'features/splash/splash_screen.dart';
import 'package:provider/provider.dart';
import 'language_provider.dart';
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Supabase.initialize(
    url: supabaseUrl,
    anonKey: supabaseAnonKey,
  );
  print('USER: ${Supabase.instance.client.auth.currentUser}');
print('SESSION: ${Supabase.instance.client.auth.currentSession}');

  runApp(
  ChangeNotifierProvider(
    create: (_) => LanguageProvider(),
    child: const OneDistrictApp(),
  ),
);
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
      home: const SplashScreen(),
    );
  },
);
  }
}