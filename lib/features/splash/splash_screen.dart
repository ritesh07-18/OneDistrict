import 'dart:async';

import 'package:flutter/material.dart';

import '../home/home_screen.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../auth/signup_screen.dart';
import '../auth/login_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() =>
      _SplashScreenState();
}

class _SplashScreenState
    extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
Timer(
  const Duration(seconds: 2),
  () {
    if (Supabase.instance.client.auth.currentUser ==
        null) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) =>
              const SignupScreen()
        ),
      );
    } else {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) =>
              const HomeScreen(),
        ),
      );
    }
  },
);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor:
          const Color(0xFFF8FAFC),
      body: Center(
        child: Column(
          mainAxisAlignment:
              MainAxisAlignment.center,
          children: [
            Image.asset(
              'assets/images/logo.png',
              width: 180,
            ),
            const SizedBox(
              height: 12,
            ),
           
            const SizedBox(
              height: 12,
            ),
            const Text(
              'Buy • Sell • Discover',
              style: TextStyle(
                fontSize: 16,
                color: Colors.grey,
              ),
            ),
            const SizedBox(
              height: 24,
            ),
            const Text(
              'Local Marketplace',
              style: TextStyle(
                color:
                    Color.fromARGB(255, 6, 2, 212),
                fontWeight:
                    FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}