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

  /// Translates a key and replaces {placeholder} tokens with the given values.
  /// Example: trWith('expires_in', {'title': 'X', 'days': '3'})
  String trWith(String key, Map<String, String> values) {
    var text = tr(key);
    values.forEach((k, v) {
      text = text.replaceAll('{$k}', v);
    });
    return text;
  }

  /// Translates a category name (from categories.dart) into the current language.
  String trCategory(String name) {
    return categoryTranslations[
            _locale.languageCode]?[name] ??
        name;
  }
}
