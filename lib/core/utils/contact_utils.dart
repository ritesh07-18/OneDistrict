import 'package:flutter/foundation.dart';
import 'package:flutter_phone_direct_caller/flutter_phone_direct_caller.dart';
import 'package:url_launcher/url_launcher.dart';

/// Cross-platform phone dialing.
///
/// On native apps this calls the number directly (as the app always has).
/// On web there is no calling plugin, so we fall back to the browser's
/// `tel:` handler (opens the OS dialer).
class ContactUtils {
  static Future<void> callPhone(String phone) async {
    final digits = phone.replaceAll(RegExp(r'[^0-9+]'), '');
    if (digits.isEmpty) return;

    if (!kIsWeb) {
      try {
        final ok = await FlutterPhoneDirectCaller.callNumber(digits);
        if (ok == true) return;
      } catch (_) {
        // fall through to the tel: link
      }
    }

    try {
      final uri = Uri(scheme: 'tel', path: digits);
      await launchUrl(uri);
    } catch (_) {
      // best effort only
    }
  }
}