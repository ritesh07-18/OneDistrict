import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:onedistrict/l10n/language_provider.dart';
import 'package:onedistrict/core/theme/app_colors.dart';
import 'package:onedistrict/features/grocery/models/grocery_models.dart';
import 'package:onedistrict/features/grocery/models/grocery_order_status.dart';
import 'package:onedistrict/features/grocery/screens/grocery_owner_orders_screen.dart';
import 'package:onedistrict/features/grocery/screens/order_tracking_screen.dart';
import 'package:onedistrict/features/listings/screens/listing_details_screen.dart';
import 'package:onedistrict/core/services/fcm_service.dart';
import 'package:onedistrict/core/services/notification_dedupe.dart';
import 'package:onedistrict/core/services/web_notification.dart';
import 'package:onedistrict/core/widgets/hover_toast.dart';

/// Realtime notification dispatcher.
///
/// Subscribes to Supabase Realtime and turns incoming rows into hover toasts
/// (see `HoverToast`) floating at the top of the screen, tapping through to
/// the relevant listing or grocery order.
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
            // The same event also arrives as an FCM push — show it only once.
            final key = NotificationDedupe.forOrder(
                    orderId, payload.newRecord['notification_type']?.toString()) ??
                NotificationDedupe.forListing(listingId) ??
                NotificationDedupe.forText(title, body);
            if (key != null && NotificationDedupe.hit(key)) return;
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
  /// Without [stores] this listens to order status changes for the current
  /// signed-in customer. When [stores] is provided (store owner), it listens
  /// to new orders and status changes for those stores instead, and a new
  /// order raises an actionable hover toast (Accept / Reject).
  static void startGroceryListening(
    BuildContext context, {
    List<GroceryStore> stores = const [],
  }) {
    _groceryChannel?.unsubscribe();
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId == null || userId.isEmpty) return;

    final channel = Supabase.instance.client
        .channel('grocery-orders-${userId.hashCode}-${DateTime.now().microsecondsSinceEpoch}');

    if (stores.isEmpty) {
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
      for (final store in stores) {
        channel
            .onPostgresChanges(
              event: PostgresChangeEvent.insert,
              schema: 'public',
              table: 'grocery_orders',
              filter: PostgresChangeFilter(
                type: PostgresChangeFilterType.eq,
                column: 'store_id',
                value: store.id,
              ),
              callback: (payload) => _groceryNewOrderToast(context, payload, store),
            )
            .onPostgresChanges(
              event: PostgresChangeEvent.update,
              schema: 'public',
              table: 'grocery_orders',
              filter: PostgresChangeFilter(
                type: PostgresChangeFilterType.eq,
                column: 'store_id',
                value: store.id,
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
    final key = NotificationDedupe.forOrder(newRec['id'], 'status:$status');
    if (key != null && NotificationDedupe.hit(key)) return;
    final tr = Provider.of<LanguageProvider>(context, listen: false).tr;
    final label = tr('od_status_${OrderStatus.labelKey(status)}');
    final orderNo = newRec['order_no']?.toString() ?? newRec['id']?.toString() ?? '';
    _snack(context, '${tr('od_order')} $orderNo', label);
  }

  static void _groceryNewOrderToast(
      BuildContext context, PostgresChangePayload payload, GroceryStore store) {
    final newRec = payload.newRecord;
    final orderId = int.tryParse(newRec['id']?.toString() ?? '');
    if (orderId == null) return;
    final key = NotificationDedupe.forOrder(orderId, 'new');
    if (key != null && NotificationDedupe.hit(key)) return;
    final orderNo = newRec['order_no']?.toString() ?? '$orderId';
    final tr = Provider.of<LanguageProvider>(context, listen: false).tr;
    // Big, actionable hover toast: tap the card to open the order, or tap
    // Accept / Reject to jump straight into that action on the order screen.
    HoverToast.show(
      context,
      title: '${tr('od_new_order')} #$orderNo',
      body: tr('od_new_order_action'),
      icon: Icons.shopping_bag_outlined,
      accent: AppColors.success,
      duration: const Duration(seconds: 12),
      onTap: () => _openOwnerOrder(store, orderId, null),
      actions: <HoverToastAction>[
        HoverToastAction(
          label: tr('od_action_accept'),
          onPressed: () => _openOwnerOrder(store, orderId, 'accept'),
        ),
        HoverToastAction(
          label: tr('od_action_reject'),
          destructive: true,
          onPressed: () => _openOwnerOrder(store, orderId, 'reject'),
        ),
      ],
    );
  }

  /// Opens the store owner's order detail screen, optionally auto-starting an
  /// accept/reject flow so the owner lands directly on the decision.
  static void _openOwnerOrder(GroceryStore store, int orderId, String? initialAction) {
    FCMService.navigatorKey?.currentState?.push(
      MaterialPageRoute(
        builder: (_) => GroceryOwnerOrderDetailScreen(
          orderId: orderId,
          store: store,
          initialAction: initialAction,
        ),
      ),
    );
  }

  static void _snack(BuildContext context, String title, String? body,
      {VoidCallback? onTap}) {
    // Mirror every in-app notification to a native browser notification on web
    // (no-op elsewhere). Only fires if the user granted notification permission.
    WebNotification.show(title, body ?? '', onTap: onTap);
    if (!context.mounted) return;
    final tr = Provider.of<LanguageProvider>(context, listen: false).tr;
    // Hover toast at the top of the screen instead of the bottom bar.
    HoverToast.show(
      context,
      title: title,
      body: body,
      onTap: onTap,
      actionLabel: onTap != null ? tr('od_open') : null,
    );
  }
}