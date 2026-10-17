import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:onedistrict/l10n/language_provider.dart';
import 'package:onedistrict/features/grocery/models/grocery_order_status.dart';
import 'package:onedistrict/features/grocery/screens/order_tracking_screen.dart';
import 'package:onedistrict/features/listings/screens/listing_details_screen.dart';
import 'package:onedistrict/core/services/fcm_service.dart';
import 'package:onedistrict/core/services/web_notification.dart';

/// Realtime notification dispatcher.
///
/// Subscribes to Supabase Realtime and turns incoming rows into in-app
/// snackbars, tapping through to the relevant listing or grocery order.
///
/// Two channels are managed:
///  * `notifications`     - generic in-app messages (admin broadcasts, listing
///                          approval notices).
///  * `grocery_orders`    - order status changes and new orders, for both the
///                          customer and the store owner.
///
/// Called by `NotificationListenerWrapper` (see `lib/app/widgets/`), which owns
/// the subscription lifecycle and ties the grocery channel to the auth session.
class NotificationService {
  static RealtimeChannel? _channel;
  static RealtimeChannel? _groceryChannel;

  static void startListening(BuildContext context) {
    _channel?.unsubscribe();
    _channel = Supabase.instance.client.channel('notifications-channel')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'notifications',
          callback: (payload) {
            // Delivery-partner notifications go to the delivery-partner app,
            // never the consumer app (they share one auth user pool).
            if (payload.newRecord['recipient_role']?.toString() == 'partner') {
              return;
            }
            final title = payload.newRecord['title']?.toString() ?? 'New notification';
            final body = payload.newRecord['body']?.toString() ?? '';
            final listingId =
                int.tryParse(payload.newRecord['listing_id']?.toString() ?? '');
            final orderId =
                int.tryParse(payload.newRecord['order_id']?.toString() ?? '');
            if (listingId != null && listingId > 0) {
              _snack(context, title, body.isEmpty ? null : body,
                  onTap: () => _openListing(context, listingId));
            } else if (orderId != null && orderId > 0) {
              _snack(context, title, body.isEmpty ? null : body,
                  onTap: () => _openOrder(orderId));
            } else {
              _snack(context, title, body.isEmpty ? null : body);
            }
          },
        )
        .subscribe();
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
      debugPrint('OPEN LISTING FROM NOTIFICATION ERROR: $e');
    }
  }

  static void _openOrder(int orderId) {
    FCMService.navigatorKey?.currentState?.push(
      MaterialPageRoute(
        builder: (_) => OrderTrackingScreen(orderId: orderId),
      ),
    );
  }

  /// Listens to grocery order events.
  ///
  /// Without [storeIds] this listens to order status changes for the current
  /// signed-in customer. When [storeIds] is provided (store owner), it listens
  /// to new orders and status changes for those stores instead.
  static void startGroceryListening(
    BuildContext context, {
    List<int> storeIds = const [],
  }) {
    _groceryChannel?.unsubscribe();
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId == null || userId.isEmpty) return;

    final channel = Supabase.instance.client
        .channel('grocery-orders-${userId.hashCode}-${DateTime.now().microsecondsSinceEpoch}');

    if (storeIds.isEmpty) {
      channel.onPostgresChanges(
        event: PostgresChangeEvent.update,
        schema: 'public',
        table: 'grocery_orders',
        filter: PostgresChangeFilter(
          type: PostgresChangeFilterType.eq,
          column: 'customer_id',
          value: userId,
        ),
        callback: (payload) => _groceryStatusSnack(context, payload),
      );
    } else {
      for (final storeId in storeIds) {
        channel
            .onPostgresChanges(
              event: PostgresChangeEvent.insert,
              schema: 'public',
              table: 'grocery_orders',
              filter: PostgresChangeFilter(
                type: PostgresChangeFilterType.eq,
                column: 'store_id',
                value: storeId,
              ),
              callback: (payload) => _groceryNewOrderSnack(context, payload),
            )
            .onPostgresChanges(
              event: PostgresChangeEvent.update,
              schema: 'public',
              table: 'grocery_orders',
              filter: PostgresChangeFilter(
                type: PostgresChangeFilterType.eq,
                column: 'store_id',
                value: storeId,
              ),
              callback: (payload) => _groceryStatusSnack(context, payload),
            );
      }
    }
    _groceryChannel = channel..subscribe();
  }

  static void stopListening() {
    _channel?.unsubscribe();
    _channel = null;
  }

  static void stopGroceryListening() {
    _groceryChannel?.unsubscribe();
    _groceryChannel = null;
  }

  static void _groceryStatusSnack(BuildContext context, PostgresChangePayload payload) {
    final newRec = payload.newRecord;
    final status = newRec['status']?.toString() ?? '';
    final tr = Provider.of<LanguageProvider>(context, listen: false).tr;
    final label = tr('od_status_${OrderStatus.labelKey(status)}');
    final orderNo = newRec['order_no']?.toString() ?? newRec['id']?.toString() ?? '';
    _snack(context, '${tr('od_order')} $orderNo', label);
  }

  static void _groceryNewOrderSnack(BuildContext context, PostgresChangePayload payload) {
    final newRec = payload.newRecord;
    final orderNo = newRec['order_no']?.toString() ?? newRec['id']?.toString() ?? '';
    final tr = Provider.of<LanguageProvider>(context, listen: false).tr;
    _snack(context, '${tr('od_new_order')} #$orderNo', null);
  }

  static void _snack(BuildContext context, String title, String? body,
      {VoidCallback? onTap}) {
    // Mirror every in-app notification to a native browser notification on web
    // (no-op elsewhere). Only fires if the user granted notification permission.
    WebNotification.show(title, body ?? '', onTap: onTap);
    if (!context.mounted) return;
    final theme = Theme.of(context).colorScheme;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: theme.primary,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        content: GestureDetector(
          onTap: onTap,
          child: Text(
            body != null && body.isNotEmpty ? '$title\n$body' : title,
            style: TextStyle(color: theme.onPrimary),
          ),
        ),
        duration: const Duration(seconds: 3),
        action: onTap != null
            ? SnackBarAction(
                label: Provider.of<LanguageProvider>(context, listen: false).tr('od_open'),
                textColor: theme.onPrimary,
                onPressed: onTap,
              )
            : null,
      ),
    );
  }
}