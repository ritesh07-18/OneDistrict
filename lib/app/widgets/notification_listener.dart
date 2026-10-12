import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:onedistrict/core/services/notification_service.dart';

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
  StreamSubscription<AuthState>? _authSub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      NotificationService.startListening(context);
      NotificationService.startGroceryListening(context);
    });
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
