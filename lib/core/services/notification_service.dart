import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:onedistrict/l10n/language_provider.dart';
import 'package:onedistrict/features/listings/screens/listing_details_screen.dart';
import 'package:onedistrict/core/services/fcm_service.dart';
import 'package:onedistrict/core/services/notification_dedupe.dart';
import 'package:onedistrict/core/services/web_notification.dart';
import 'package:onedistrict/core/widgets/hover_toast.dart';

/// Realtime notification dispatcher.
class NotificationService {
  static RealtimeChannel? _channel;

  static void startListening(BuildContext context) {
    _channel?.unsubscribe();
    _channel = Supabase.instance.client.channel('notifications-channel')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'notifications',
          callback: (payload) => _handleNotification(context, payload),
        )
        .subscribe();
  }

  static Future<void> _handleNotification(
      BuildContext context, PostgresChangePayload payload) async {
    if (payload.newRecord['recipient_role']?.toString() == 'partner') {
      return;
    }
    final title = payload.newRecord['title']?.toString() ?? 'New notification';
    final body = payload.newRecord['body']?.toString() ?? '';
    final listingId =
        int.tryParse(payload.newRecord['listing_id']?.toString() ?? '');

    if (!context.mounted) return;

    final key = NotificationDedupe.forListing(listingId) ??
        NotificationDedupe.forText(title, body);
    if (key != null && NotificationDedupe.hit(key)) return;
    if (listingId != null && listingId > 0) {
      _snack(context, title, body.isEmpty ? null : body,
          onTap: () => _openListing(context, listingId));
    } else {
      _snack(context, title, body.isEmpty ? null : body);
    }
  }

  static Future<void> _openListing(BuildContext context, int listingId) async {
    try {
      final rows = await Supabase.instance.client
          .from('listings')
          .select()
          .eq('id', listingId)
          .limit(1);
      if (rows.isEmpty || !context.mounted) return;
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ListingDetailsScreen(
            listing: Map<String, dynamic>.from(rows.first),
          ),
        ),
      );
    } catch (e) {
      debugPrint('OPEN LISTING FROM NOTIFICATION ERROR: ');
    }
  }

  static void startStoreListening(
    BuildContext context, {
    List<dynamic> stores = const [],
  }) {
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId == null || userId.isEmpty) return;
  }

  static void stopListening() {
    _channel?.unsubscribe();
    _channel = null;
  }

  static void _snack(BuildContext context, String title, String? body,
      {VoidCallback? onTap}) {
    WebNotification.show(title, body ?? '', onTap: onTap);
    if (!context.mounted) return;
    final tr = Provider.of<LanguageProvider>(context, listen: false).tr;
    HoverToast.show(
      context,
      title: title,
      body: body,
      onTap: onTap,
      actionLabel: onTap != null ? tr('od_open') : null,
    );
  }
}
