import 'package:flutter/material.dart';
import 'package:onedistrict/l10n/translations.dart';

class LanguageProvider extends ChangeNotifier {
  /// Last known app language, readable from non-widget code (e.g. the local
  /// notification scheduler) so notifications greet in the user's language.
  static String lastLocaleCode = 'en';

  Locale _locale = const Locale('en');

  Locale get locale => _locale;

  bool get isHindi =>
      _locale.languageCode == 'hi';

  void toggleLanguage() {
    _locale = isHindi
        ? const Locale('en')
        : const Locale('hi');

    lastLocaleCode = _locale.languageCode;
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
