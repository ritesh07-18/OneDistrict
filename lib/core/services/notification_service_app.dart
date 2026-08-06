import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class NotificationServiceApp {
  static RealtimeChannel? _channel;

  static void startListening(BuildContext context) {
    _channel?.unsubscribe();
    _channel = Supabase.instance.client.channel('notifications-channel')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'notifications',
          callback: (payload) {
            final title = payload.newRecord['title']?.toString() ?? 'New notification';
            final body = payload.newRecord['body']?.toString() ?? '';
            if (context.mounted) {
              final theme = Theme.of(context).colorScheme;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  backgroundColor: theme.primary,
                  behavior: SnackBarBehavior.floating,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  content: Text(
                    body.isNotEmpty ? '$title\n$body' : title,
                    style: TextStyle(color: theme.onPrimary),
                  ),
                  duration: const Duration(seconds: 5),
                ),
              );
            }
          },
        )
        .subscribe();
  }

  static void stopListening() {
    _channel?.unsubscribe();
    _channel = null;
  }
}
