import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AuthProvider extends ChangeNotifier {
  User? _user;
  bool _initialized = false;

  User? get user => _user;
  bool get isLoggedIn => _user != null;
  bool get isInitialized => _initialized;

  AuthProvider() {
    _init();
  }

  void _init() {
    try {
      _user = Supabase.instance.client.auth.currentUser;
      _initialized = true;
      notifyListeners();

      Supabase.instance.client.auth.onAuthStateChange.listen((data) {
        _user = data.session?.user;
        notifyListeners();
      });
    } catch (e) {
      debugPrint('AuthProvider initialization deferred: $e');
      _user = null;
      _initialized = true;
      notifyListeners();
    }
  }
}
