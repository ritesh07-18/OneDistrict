import 'package:flutter/material.dart';
import 'translations.dart';

class LanguageProvider extends ChangeNotifier {
  Locale _locale = const Locale('en');

  Locale get locale => _locale;

  bool get isHindi =>
      _locale.languageCode == 'hi';

  void toggleLanguage() {
    _locale = isHindi
        ? const Locale('en')
        : const Locale('hi');

    notifyListeners();
  }

  String tr(String key) {
    return translations[
            _locale.languageCode]?[key] ??
        key;
  }
}