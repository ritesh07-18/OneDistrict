// This file is compiled ONLY for web builds via the conditional import in
// web_notification.dart, so dart:html never leaks into mobile/desktop binaries.
// ignore: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:html' as html;

/// Thin wrapper around the browser Notification API.
///
/// Shows OS/browser notifications while the site is open (the tab may be
/// backgrounded). Requiring the user to grant permission keeps it respectful of
/// browser policy.
class WebNotification {
  static bool get isSupported {
    try {
      return html.Notification.supported;
    } catch (_) {
      return false;
    }
  }

  /// 'granted' | 'denied' | 'default' | 'unsupported'.
  static String get permission {
    try {
      if (!html.Notification.supported) return 'unsupported';
      return html.Notification.permission ?? 'default';
    } catch (_) {
      return 'unsupported';
    }
  }

  static Future<String> requestPermission() async {
    try {
      if (!html.Notification.supported) return 'unsupported';
      final result = await html.Notification.requestPermission();
      return result.toString();
    } catch (_) {
      return 'denied';
    }
  }

  static void show(String title, String body, {void Function()? onTap}) {
    try {
      if (!html.Notification.supported) return;
      if (html.Notification.permission != 'granted') return;
      final notification = html.Notification(
        title,
        body: body.isEmpty ? null : body,
      );
      notification.onClick.listen((_) {
        // Close the bubble so it does not linger in the notification centre.
        // (The browser brings the tab to the front on its own.)
        try {
          notification.close();
        } catch (_) {
          // ignore
        }
        onTap?.call();
      });
    } catch (_) {
      // Never let a notification failure break the caller.
    }
  }
}
