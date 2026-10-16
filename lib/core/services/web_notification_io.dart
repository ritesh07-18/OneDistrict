/// Non-web stub for [WebNotification]. Every method is a no-op so callers can
/// invoke it unconditionally without a `kIsWeb` guard.
class WebNotification {
  static bool get isSupported => false;

  static String get permission => 'unsupported';

  static Future<String> requestPermission() async => 'unsupported';

  static void show(String title, String body, {void Function()? onTap}) {}
}
