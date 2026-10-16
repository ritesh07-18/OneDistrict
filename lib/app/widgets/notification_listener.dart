import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:onedistrict/core/services/notification_service.dart';
import 'package:onedistrict/core/services/web_notification.dart';
import 'package:onedistrict/l10n/language_provider.dart';

/// Bridges Supabase's auth session lifecycle to the realtime notification
/// subscriptions.
///
/// While a session is active the app listens on:
///  * the generic `notifications` table (admin broadcasts), and
///  * the `grocery_orders` table (customer + store owner order updates).
///
/// The grocery subscription is (re)started on sign-in, token refresh and
/// initial session, and torn down on sign-out, so a user never receives another
/// account's order events.
class NotificationListenerWrapper extends StatefulWidget {
  final Widget child;
  const NotificationListenerWrapper({super.key, required this.child});

  @override
  State<NotificationListenerWrapper> createState() => _NotificationListenerWrapperState();
}

class _NotificationListenerWrapperState extends State<NotificationListenerWrapper> {
  static const String _promptedKey = 'web_notif_prompted';
  StreamSubscription<AuthState>? _authSub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      NotificationService.startListening(context);
      NotificationService.startGroceryListening(context);
    });
    _maybePromptBrowserNotifications();
    _authSub = Supabase.instance.client.auth.onAuthStateChange.listen((state) {
      if (!mounted) return;
      if (state.event == AuthChangeEvent.signedIn ||
          state.event == AuthChangeEvent.tokenRefreshed ||
          state.event == AuthChangeEvent.initialSession) {
        NotificationService.startGroceryListening(context);
      } else if (state.event == AuthChangeEvent.signedOut) {
        NotificationService.stopGroceryListening();
      }
    });
  }

  /// On web, offer once to turn on native browser notifications. The user must
  /// accept the browser permission prompt; after that every incoming order /
  /// broadcast notification also pops a desktop notification (see
  /// [WebNotification] + [NotificationService]).
  Future<void> _maybePromptBrowserNotifications() async {
    if (!WebNotification.isSupported) return;
    if (WebNotification.permission != 'default') return;

    // Delay so the splash settles and a ScaffoldMessenger exists.
    await Future<void>.delayed(const Duration(seconds: 4));
    if (!mounted) return;

    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_promptedKey) == true) return;
    await prefs.setBool(_promptedKey, true);
    if (!mounted) return;

    final tr = Provider.of<LanguageProvider>(context, listen: false).tr;
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;

    messenger.showSnackBar(
      SnackBar(
        content: Text(tr('od_web_notif_prompt')),
        duration: const Duration(seconds: 10),
        action: SnackBarAction(
          label: tr('od_enable'),
          onPressed: () async {
            final result = await WebNotification.requestPermission();
            if (result == 'granted') {
              WebNotification.show(
                tr('od_web_notif_enabled_title'),
                tr('od_web_notif_enabled_body'),
              );
            }
          },
        ),
      ),
    );
  }

  @override
  void dispose() {
    _authSub?.cancel();
    NotificationService.stopListening();
    NotificationService.stopGroceryListening();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
