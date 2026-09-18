import '../../translations.dart';

/// Shared "friendly" greeting logic used both by the dashboard banner and the
/// personalized local notifications, so the app and its notifications speak
/// the exact same tone — time-of-day greetings plus festival wishes, in the
/// user's language.
class FriendlyGreeting {
  FriendlyGreeting._();

  /// Season codes used by [season], mirroring the days the app is most likely
  /// to talk about Dandiya Night / Navratri, Diwali, Holi and national days.
  static const String seasonNavratri = 'navratri';
  static const String seasonDiwali = 'diwali';
  static const String seasonHoli = 'holi';
  static const String seasonNewYear = 'new_year';
  static const String seasonIndependence = 'independence';
  static const String seasonChristmas = 'christmas';

  static String _periodKey(int hour) {
    if (hour >= 5 && hour < 12) return 'good_morning';
    if (hour >= 12 && hour < 17) return 'good_afternoon';
    if (hour >= 17 && hour < 21) return 'good_evening';
    return 'good_night';
  }

  /// Time-of-day greeting word, e.g. "Good morning" (or the Hindi equivalent).
  static String wordOfHour(int hour, {bool hindi = false}) {
    return translations[hindi ? 'hi' : 'en']![_periodKey(hour)]!;
  }

  /// A small emoji matching the time of day.
  static String emojiOfHour(int hour) {
    if (hour >= 5 && hour < 12) return '☀️';
    if (hour >= 12 && hour < 17) return '🌞';
    if (hour >= 17 && hour < 21) return '🌇';
    return '🌙';
  }

  /// Festival season for [date], or null on a normal day.
  static String? season(DateTime date) {
    final m = date.month;
    final day = date.day;
    if ((m == 9 && day >= 25) || m == 10) return seasonNavratri;
    if (m == 11 || (m == 12 && day <= 5)) return seasonDiwali;
    if (m == 3) return seasonHoli;
    if (m == 1 && day <= 15) return seasonNewYear;
    if (m == 8) return seasonIndependence;
    if (m == 12 && day >= 20) return seasonChristmas;
    return null;
  }

  /// A short festival wish ("Happy Navratri! 🪩") or empty on a normal day.
  static String wish({required bool hindi, DateTime? date}) {
    final s = season(date ?? DateTime.now());
    if (s == null) return '';
    return translations[hindi ? 'hi' : 'en']!['wish_$s'] ?? '';
  }

  /// Builds the friendly greeting line for a screen header.
  ///
  /// With a name: "Good morning, Rishabh! ☀️" and, on a festival day, appends
  /// "Happy Navratri! 🪩" — otherwise it stays a plain "Good morning! ☀️".
  static String dashText(String? name, {required bool hindi, DateTime? date}) {
    final d = date ?? DateTime.now();
    final word = wordOfHour(d.hour, hindi: hindi);
    final line = (name == null || name.isEmpty)
        ? '$word! ${emojiOfHour(d.hour)}'
        : '$word, $name! ${emojiOfHour(d.hour)}';
    final festivalWish = wish(hindi: hindi, date: d);
    return festivalWish.isEmpty ? line : '$line\n$festivalWish';
  }
}