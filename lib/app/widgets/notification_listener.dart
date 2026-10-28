import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:onedistrict/core/services/notification_service.dart';
import 'package:onedistrict/core/services/web_notification.dart';
import 'package:onedistrict/core/widgets/hover_toast.dart';
import 'package:onedistrict/l10n/language_provider.dart';

/// Bridges Supabase's auth session lifecycle to the realtime notification
/// subscriptions.
///
/// While a session is active the app listens on:
///  * the generic `notifications` table (admin broadcasts)
class NotificationListenerWrapper extends StatefulWidget {
  final Widget child;
  const NotificationListenerWrapper({super.key, required this.child});

  @override
  State<NotificationListenerWrapper> createState() => _NotificationListenerWrapperState();
}

class _NotificationListenerWrapperState extends State<NotificationListenerWrapper> {
  static const String _promptedKey = 'web_notif_prompted';
  static const String _promptedAtKey = 'web_notif_prompted_at';
  static const Duration _repromptAfter = Duration(days: 7);
  StreamSubscription<AuthState>? _authSub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      NotificationService.startListening(context);
    });
    _maybePromptBrowserNotifications();
    _authSub = Supabase.instance.client.auth.onAuthStateChange.listen((state) {
      if (!mounted) return;
    });
  }

  /// On web, offer to turn on native browser notifications. The user must
  /// accept the browser permission prompt; after that every incoming broadcast
  /// notification also pops a desktop notification (see [WebNotification] + [NotificationService]).
  ///
  /// The offer is repeated once a week while the permission is still missing,
  /// so a dismissed prompt does not lock the user out for good.
  Future<void> _maybePromptBrowserNotifications() async {
    if (!WebNotification.isSupported) return;
    if (WebNotification.permission != 'default') return;

    // Delay so the splash settles and a ScaffoldMessenger exists.
    await Future<void>.delayed(const Duration(seconds: 4));
    if (!mounted) return;

    final prefs = await SharedPreferences.getInstance();
    final lastPrompt = prefs.getInt(_promptedAtKey);
    if (lastPrompt != null) {
      final elapsed = DateTime.now()
          .difference(DateTime.fromMillisecondsSinceEpoch(lastPrompt));
      if (elapsed < _repromptAfter) return;
    } else if (prefs.getBool(_promptedKey) == true) {
      // Promoted from the old boolean flag — treat it as prompted long ago so
      // the user gets one more chance to enable notifications.
    } else {
      // Never prompted — fall through and ask.
    }
    await prefs.setBool(_promptedKey, true);
    await prefs.setInt(_promptedAtKey, DateTime.now().millisecondsSinceEpoch);
    if (!mounted) return;

    final tr = Provider.of<LanguageProvider>(context, listen: false).tr;
    if (!mounted) return;

    HoverToast.show(
      context,
      title: tr('od_web_notif_prompt'),
      icon: Icons.notifications_active_outlined,
      duration: const Duration(seconds: 10),
      onTap: () async {
        final result = await WebNotification.requestPermission();
        if (result == 'granted') {
          WebNotification.show(
            tr('od_web_notif_enabled_title'),
            tr('od_web_notif_enabled_body'),
          );
        }
      },
      actionLabel: tr('od_enable'),
    );
  }

  @override
  void dispose() {
    _authSub?.cancel();
    NotificationService.stopListening();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
