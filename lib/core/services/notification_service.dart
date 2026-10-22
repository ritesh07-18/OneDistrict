import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:onedistrict/l10n/language_provider.dart';
import 'package:onedistrict/core/theme/app_colors.dart';
import 'package:onedistrict/features/grocery/models/grocery_models.dart';
import 'package:onedistrict/features/grocery/models/grocery_order_status.dart';
import 'package:onedistrict/features/grocery/screens/grocery_owner_orders_screen.dart';
import 'package:onedistrict/features/grocery/screens/order_tracking_screen.dart';
import 'package:onedistrict/features/grocery/services/grocery_service.dart';
import 'package:onedistrict/features/listings/screens/listing_details_screen.dart';
import 'package:onedistrict/core/services/fcm_service.dart';
import 'package:onedistrict/core/services/notification_dedupe.dart';
import 'package:onedistrict/core/services/web_notification.dart';
import 'package:onedistrict/core/widgets/hover_toast.dart';

/// Realtime notification dispatcher.
///
/// Subscribes to Supabase Realtime and turns incoming rows into hover toasts
/// (see `HoverToast`) floating at the top of the screen, tapping through to
/// the relevant listing or grocery order. Every toast is mirrored to a
/// desktop/browser notification (see [WebNotification]) so a store owner also
/// sees order activity while the browser tab is in the background.
///
/// Three channels are managed:
///  * `notifications`      - generic in-app messages (admin broadcasts, listing
///                           approval notices, grocery milestones).
///  * `grocery_orders`     - order status changes of the orders the signed-in
///                           user placed (customer side).
///  * `grocery_orders`     - new orders + status changes of the stores the
///                           signed-in user manages (store-owner side).
///
/// The customer and the store-owner subscriptions live on two separate
/// channels so that one never replaces the other — a store owner who also
/// shops keeps both feeds alive.
///
/// Called by `NotificationListenerWrapper` (see `lib/app/widgets/`), which owns
/// the subscription lifecycle and ties the grocery channels to the auth session.
class NotificationService {
  static RealtimeChannel? _channel;
  static RealtimeChannel? _groceryChannel;
  static RealtimeChannel? _groceryStoreChannel;

  /// Stores whose orders the signed-in user manages. Used to route a
  /// notification to the store-facing order screen instead of the customer
  /// tracking screen.
  static List<GroceryStore> _ownedStores = const <GroceryStore>[];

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

  /// Turns a `notifications` row into a toast + desktop notification.
  static Future<void> _handleNotification(
      BuildContext context, PostgresChangePayload payload) async {
    // Delivery-partner notifications go to the delivery-partner app,
    // never the consumer app (they share one auth user pool).
    if (payload.newRecord['recipient_role']?.toString() == 'partner') {
      return;
    }
    final title = payload.newRecord['title']?.toString() ?? 'New notification';
    final body = payload.newRecord['body']?.toString() ?? '';
    final type = (payload.newRecord['notification_type']?.toString() ?? '')
        .toUpperCase();
    final listingId =
        int.tryParse(payload.newRecord['listing_id']?.toString() ?? '');
    final orderId =
        int.tryParse(payload.newRecord['order_id']?.toString() ?? '');

    // A new order for a store the user manages is raised by the store channel
    // with an actionable toast (Accept / Reject). Resolve the order first so
    // this generic row does not duplicate it.
    if (type == 'NEW_ORDER' && orderId != null && orderId > 0) {
      final mine = await _orderBelongsToOwnedStore(orderId);
      if (mine) return;
    }
    if (!context.mounted) return;

    // The same event also arrives as an FCM push — show it only once.
    final key = NotificationDedupe.forOrderEvent(orderId, type) ??
        NotificationDedupe.forListing(listingId) ??
        NotificationDedupe.forText(title, body);
    if (key != null && NotificationDedupe.hit(key)) return;
    if (listingId != null && listingId > 0) {
      _snack(context, title, body.isEmpty ? null : body,
          onTap: () => _openListing(context, listingId));
    } else if (orderId != null && orderId > 0) {
      _snack(context, title, body.isEmpty ? null : body,
          onTap: () => _openOrderForUser(orderId));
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
      debugPrint('OPEN LISTING FROM NOTIFICATION ERROR: $e');
    }
  }

  /// Opens the screen that fits the user's role for this order: the store
  /// owner's order detail when the order belongs to a store the user manages,
  /// otherwise the customer tracking screen.
  static void _openOrderForUser(int orderId, {int? storeId, String? customerId}) {
    if (storeId == null || customerId == null) {
      _resolveOrder(orderId).then((target) {
        _routeToOrder(
          orderId,
          target.storeId ?? storeId,
          target.customerId ?? customerId,
        );
      });
      return;
    }
    _routeToOrder(orderId, storeId, customerId);
  }

  static void _routeToOrder(int orderId, int? storeId, String? customerId) {
    final currentUserId = Supabase.instance.client.auth.currentUser?.id;
    final isOwnPurchase = customerId != null && customerId == currentUserId;
    if (!isOwnPurchase && storeId != null && _managesStore(storeId)) {
      _openOwnerOrderById(storeId, orderId);
      return;
    }
    _openCustomerOrder(orderId);
  }

  /// True when the signed-in user owns the given store (an explicit store
  /// subscription is running for it).
  static bool _ownsStore(int storeId) {
    for (final store in _ownedStores) {
      if (store.id == storeId) return true;
    }
    return false;
  }

  /// True when the signed-in user may act on the orders of the given store —
  /// its owner or an administrator.
  static bool _managesStore(int storeId) {
    if (_ownsStore(storeId)) return true;
    return GroceryService.isAdmin;
  }

  /// Reads the store + customer of an order so the notification can be routed
  /// to the right screen. RLS keeps this to orders the user may see.
  static Future<_OrderTarget> _resolveOrder(int orderId) async {
    try {
      final rows = await Supabase.instance.client
          .from('grocery_orders')
          .select('id, store_id, customer_id')
          .eq('id', orderId)
          .limit(1);
      if (rows.isEmpty) return const _OrderTarget(null, null);
      return _OrderTarget(
        int.tryParse(rows.first['store_id']?.toString() ?? ''),
        rows.first['customer_id']?.toString(),
      );
    } catch (e) {
      debugPrint('RESOLVE ORDER ERROR: $e');
      return const _OrderTarget(null, null);
    }
  }

  /// True when the order belongs to one of the stores the user manages.
  static Future<bool> _orderBelongsToOwnedStore(int orderId) async {
    final target = await _resolveOrder(orderId);
    final storeId = target.storeId;
    if (storeId == null) return false;
    return _ownsStore(storeId);
  }

  static void _openCustomerOrder(int orderId) {
    FCMService.navigatorKey?.currentState?.push(
      MaterialPageRoute(
        builder: (_) => OrderTrackingScreen(orderId: orderId),
      ),
    );
  }

  static Future<void> _openOwnerOrderById(int storeId, int orderId) async {
    GroceryStore? store;
    for (final owned in _ownedStores) {
      if (owned.id == storeId) {
        store = owned;
        break;
      }
    }
    store ??= await GroceryService.fetchStore(storeId);
    if (store == null) {
      _openCustomerOrder(orderId);
      return;
    }
    final target = store;
    FCMService.navigatorKey?.currentState?.push(
      MaterialPageRoute(
        builder: (_) => GroceryOwnerOrderDetailScreen(
          orderId: orderId,
          store: target,
        ),
      ),
    );
  }

  /// Listens to grocery order events.
  ///
  /// Two independent realtime channels are used so that neither side replaces
  /// the other:
  ///  * the customer channel — status changes of the orders this user placed;
  ///  * the store channel — new orders (raised as an actionable hover toast
  ///    with Accept / Reject) and status changes of the stores the user
  ///    manages.
  ///
  /// Both stay active at the same time, so a store owner who also shops keeps
  /// receiving customer updates.
  static void startGroceryListening(
    BuildContext context, {
    List<GroceryStore> stores = const <GroceryStore>[],
  }) {
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId == null || userId.isEmpty) return;
    // Keep the known stores when none are passed in — the customer-only start
    // must not wipe the owner routing of a store owner.
    if (stores.isNotEmpty) _ownedStores = stores;
    _startCustomerChannel(context, userId);
    _startStoreChannel(context, stores);
  }

  static void _startCustomerChannel(BuildContext context, String userId) {
    _groceryChannel?.unsubscribe();
    _groceryChannel = Supabase.instance.client
        .channel('grocery-orders-customer-${userId.hashCode}-'
            '${DateTime.now().microsecondsSinceEpoch}')
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'grocery_orders',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'customer_id',
            value: userId,
          ),
          callback: (payload) => _groceryStatusSnack(context, payload),
        )
        .subscribe();
  }

  static void _startStoreChannel(
      BuildContext context, List<GroceryStore> stores) {
    // No stores to watch — keep a channel that is already running (an admin
    // watches every store once the owner screen was opened).
    if (stores.isEmpty) return;
    _groceryStoreChannel?.unsubscribe();
    final channel = Supabase.instance.client.channel(
        'grocery-orders-store-${DateTime.now().microsecondsSinceEpoch}');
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
    _groceryStoreChannel = channel..subscribe();
  }

  static void stopListening() {
    _channel?.unsubscribe();
    _channel = null;
  }

  static void stopGroceryListening() {
    _groceryChannel?.unsubscribe();
    _groceryChannel = null;
    _groceryStoreChannel?.unsubscribe();
    _groceryStoreChannel = null;
    _ownedStores = const <GroceryStore>[];
  }

  static void _groceryStatusSnack(BuildContext context, PostgresChangePayload payload) {
    final newRec = payload.newRecord;
    final status = newRec['status']?.toString() ?? '';
    final orderId = int.tryParse(newRec['id']?.toString() ?? '');
    // Canonical token: the same milestone is also delivered as a notification
    // row (ORDER_PACKED) — both collapse into one toast.
    final key = NotificationDedupe.forOrderEvent(orderId, status);
    if (key != null && NotificationDedupe.hit(key)) return;
    if (orderId == null || orderId <= 0) return;
    final tr = Provider.of<LanguageProvider>(context, listen: false).tr;
    final label = tr('od_status_${OrderStatus.labelKey(status)}');
    final orderNo = newRec['order_no']?.toString() ?? '$orderId';
    final storeId = int.tryParse(newRec['store_id']?.toString() ?? '');
    final customerId = newRec['customer_id']?.toString();
    _snack(
      context,
      '${tr('od_order')} $orderNo',
      label,
      onTap: () => _openOrderForUser(
        orderId,
        storeId: storeId,
        customerId: customerId,
      ),
    );
  }

  static void _groceryNewOrderToast(
      BuildContext context, PostgresChangePayload payload, GroceryStore store) {
    final newRec = payload.newRecord;
    final orderId = int.tryParse(newRec['id']?.toString() ?? '');
    if (orderId == null) return;
    final key = NotificationDedupe.forOrderEvent(orderId, 'NEW_ORDER');
    if (key != null && NotificationDedupe.hit(key)) return;
    final orderNo = newRec['order_no']?.toString() ?? '$orderId';
    final tr = Provider.of<LanguageProvider>(context, listen: false).tr;
    final title = '${tr('od_new_order')} #$orderNo';
    final body = tr('od_new_order_action');
    // Desktop notification so the owner notices a new order even when the
    // browser tab sits in the background.
    WebNotification.show(title, body, onTap: () => _openOwnerOrder(store, orderId, null));
    // Big, actionable hover toast: tap the card to open the order, or tap
    // Accept / Reject to jump straight into that action on the order screen.
    HoverToast.show(
      context,
      title: title,
      body: body,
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

/// Store + customer of an order, used to route a notification.
class _OrderTarget {
  final int? storeId;
  final String? customerId;
  const _OrderTarget(this.storeId, this.customerId);
}
