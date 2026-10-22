import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:onedistrict/l10n/language_provider.dart';
import 'package:onedistrict/features/grocery/services/grocery_service.dart';
import 'package:onedistrict/core/services/notification_service.dart';
import 'package:onedistrict/core/utils/contact_utils.dart';
import 'package:onedistrict/core/utils/error_message.dart';
import 'package:onedistrict/core/widgets/one_district_bag_loader.dart';
import 'package:onedistrict/core/widgets/one_district_three_dot_loader.dart';
import 'package:onedistrict/core/widgets/notification_settings_tile.dart';
import 'package:onedistrict/features/grocery/models/grocery_models.dart';
import 'package:onedistrict/features/grocery/widgets/grocery_price_text.dart';
import 'package:onedistrict/features/grocery/models/grocery_order_status.dart';
import 'package:onedistrict/features/grocery/screens/grocery_products_screen.dart';
import 'package:onedistrict/features/grocery/screens/grocery_categories_screen.dart';
import 'package:onedistrict/features/grocery/screens/grocery_list_requests_screen.dart';
import 'package:onedistrict/features/grocery/screens/grocery_store_edit_screen.dart';
import 'package:onedistrict/features/events/services/razorpay_service.dart';

/// Owner / admin entry: pick a store, then manage its orders + support.
/// Admins see every store; a store owner (vendor) only sees their own stores.
class GroceryOwnerHomeScreen extends StatefulWidget {
  final GroceryStore? initialStore;
  const GroceryOwnerHomeScreen({super.key, this.initialStore});

  @override
  State<GroceryOwnerHomeScreen> createState() => _GroceryOwnerHomeScreenState();
}

class _GroceryOwnerHomeScreenState extends State<GroceryOwnerHomeScreen> {
  List<GroceryStore> _stores = [];
  bool _loading = true;
  String _error = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final stores = GroceryService.isAdmin
          ? await GroceryService.fetchStores()
          : await GroceryService.fetchMyStores();
      if (!mounted) return;
      setState(() {
        _stores = stores;
        _loading = false;
        _error = '';
      });
      NotificationService.startGroceryListening(
        context,
        stores: stores,
      );
      final initial = widget.initialStore;
      if (initial != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(builder: (_) => GroceryOwnerOrdersScreen(store: initial)),
            );
          }
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = userErrorMessage(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final tr = Provider.of<LanguageProvider>(context).tr;
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Text(tr('od_store_management')),
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            tooltip: tr('od_notifications'),
            icon: const Icon(Icons.notifications_none_outlined),
            onPressed: () => NotificationSettingsTile.showSheet(context),
          ),
        ],
      ),
      body: _loading
          ? const OneDistrictBagLoaderScreen()
          : _error.isNotEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(_error, style: const TextStyle(color: Colors.grey)),
                      const SizedBox(height: 12),
                      FilledButton.icon(onPressed: _load, icon: const Icon(Icons.refresh), label: Text(tr('retry'))),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: _stores.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, i) {
                      final store = _stores[i];
                      return InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => GroceryOwnerOrdersScreen(store: store)),
                        ),
                        child: Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.surface,
                            borderRadius: BorderRadius.circular(16),
                            boxShadow: const [BoxShadow(blurRadius: 6, color: Colors.black12, offset: Offset(0, 2))],
                          ),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF2563EB).withValues(alpha: 0.1),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: const Icon(Icons.storefront, color: Color(0xFF2563EB)),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(store.name,
                                            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                                        if (store.location.isNotEmpty)
                                          Text(store.location,
                                              style: TextStyle(fontSize: 12, color: Colors.grey[600])),
                                      ],
                                    ),
                                  ),
                                  Icon(
                                    store.isOpen ? Icons.circle : Icons.cancel,
                                    color: store.isOpen ? const Color(0xFF16A34A) : const Color(0xFFEF4444),
                                    size: 14,
                                  ),
                                  const SizedBox(width: 4),
                                  const Icon(Icons.arrow_forward_ios, size: 16, color: Colors.grey),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      onPressed: () => Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) => GroceryOwnerOrdersScreen(store: store),
                                        ),
                                      ),
                                      icon: const Icon(Icons.receipt_long, size: 18),
                                      label: Text(tr('od_orders')),
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: const Color(0xFF2563EB),
                                        side: const BorderSide(color: Color(0xFF2563EB)),
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      onPressed: () => Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) => GroceryProductsScreen(store: store),
                                        ),
                                      ),
                                      icon: const Icon(Icons.inventory_2_outlined, size: 18),
                                      label: Text(tr('od_products')),
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: const Color(0xFF2563EB),
                                        side: const BorderSide(color: Color(0xFF2563EB)),
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      onPressed: () => Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) => GroceryCategoriesScreen(store: store),
                                        ),
                                      ),
                                      icon: const Icon(Icons.category_outlined, size: 18),
                                      label: Text(tr('od_categories')),
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: const Color(0xFF7C3AED),
                                        side: const BorderSide(color: Color(0xFF7C3AED)),
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      onPressed: () => Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) => GroceryListRequestsScreen(store: store),
                                        ),
                                      ),
                                      icon: const Icon(Icons.upload_file, size: 18),
                                      label: Text(tr('od_list_requests')),
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: const Color(0xFF9333EA),
                                        side: const BorderSide(color: Color(0xFF9333EA)),
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              OutlinedButton.icon(
                                onPressed: () async {
                                  final edited = await Navigator.push<bool>(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => GroceryStoreEditScreen(store: store),
                                    ),
                                  );
                                  if (edited == true) _load();
                                },
                                icon: const Icon(Icons.edit_outlined, size: 18),
                                label: Text(tr('od_edit_store')),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: const Color(0xFF16A34A),
                                  side: const BorderSide(color: Color(0xFF16A34A)),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
    );
  }
}

/// Orders + support for a single store.
class GroceryOwnerOrdersScreen extends StatefulWidget {
  final GroceryStore store;
  const GroceryOwnerOrdersScreen({super.key, required this.store});

  @override
  State<GroceryOwnerOrdersScreen> createState() => _GroceryOwnerOrdersScreenState();
}

class _GroceryOwnerOrdersScreenState extends State<GroceryOwnerOrdersScreen> {
  final int _tab = 0;
  String _filter = 'all';
  bool _loading = true;
  String _error = '';
  List<GroceryOrder> _orders = [];
  List<Map<String, dynamic>> _support = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = '';
    });
    try {
      final orders = await GroceryService.fetchStoreOrders(widget.store.id);
      final ids = orders.map((o) => o.id).toList();
      List<Map<String, dynamic>> support = [];
      if (ids.isNotEmpty) {
        support = await GroceryService.fetchSupportRequests(orderIds: ids);
      }
      if (!mounted) return;
      setState(() {
        _orders = orders;
        _support = support;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = userErrorMessage(e);
      });
    }
  }

  Future<void> _confirmDeleteOrder(GroceryOrder order) async {
    final tr = Provider.of<LanguageProvider>(context, listen: false).tr;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('od_delete_order')),
        content: Text('${tr('od_delete_order_confirm')} #${order.orderNo.isNotEmpty ? order.orderNo : order.id}?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('cancel'))),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tr('od_delete'), style: const TextStyle(color: Color(0xFFEF4444), fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await GroceryService.deleteOrder(order.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(duration: const Duration(seconds: 3), 
          content: Text(tr('od_order_deleted')),
          behavior: SnackBarBehavior.floating,
          backgroundColor: const Color(0xFFEF4444),
        ));
      _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(duration: const Duration(seconds: 3), 
          content: Text(userErrorMessage(e)),
          behavior: SnackBarBehavior.floating,
          backgroundColor: const Color(0xFFEF4444),
        ));
    }
  }

  bool _matches(GroceryOrder o) {
    switch (_filter) {
      case 'pending':
        return o.status == OrderStatus.pending || o.status == OrderStatus.waiting;
      case 'active':
        return OrderStatus.isActive(o.status);
      case 'completed':
        return o.status == OrderStatus.delivered;
      default:
        return true;
    }
  }

  @override
  Widget build(BuildContext context) {
    final tr = Provider.of<LanguageProvider>(context).tr;
    final filtered = _orders.where(_matches).toList();
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Text(widget.store.name),
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: Column(
        children: [
          Row(
            children: [
              for (final t in [('all', tr('od_all')), ('pending', tr('od_pending')), ('active', tr('od_active')), ('completed', tr('od_completed'))])
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: ChoiceChip(
                      label: Text(t.$2, style: const TextStyle(fontSize: 12)),
                      selected: _filter == t.$1,
                      onSelected: (_) => setState(() => _filter = t.$1),
                      selectedColor: const Color(0xFF2563EB),
                      labelStyle:
                          TextStyle(color: _filter == t.$1 ? Colors.white : Theme.of(context).colorScheme.onSurface, fontWeight: FontWeight.w600),
                      showCheckmark: false,
                      side: BorderSide(color: _filter == t.$1 ? const Color(0xFF2563EB) : Theme.of(context).colorScheme.outline),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Expanded(
            child: _loading
                ? const OneDistrictBagLoaderScreen()
                : _error.isNotEmpty
                    ? Center(child: Text('$_error\n', textAlign: TextAlign.center))
                    : RefreshIndicator(
                        onRefresh: _load,
                        child: _tab == 0
                            ? filtered.isEmpty
                                ? _emptyList('${tr('od_no_orders')} ${tr('od_no_orders_note')}')
                                : ListView.separated(
                                    padding: const EdgeInsets.all(16),
                                    itemCount: filtered.length,
                                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                                    itemBuilder: (context, i) => _OwnerOrderCard(
                                      order: filtered[i],
                                      onTap: () async {
                                        await Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (_) => GroceryOwnerOrderDetailScreen(
                                              orderId: filtered[i].id,
                                              store: widget.store,
                                            ),
                                          ),
                                        );
                                        _load();
                                      },
                                      onDelete: GroceryService.isAdmin
                                          ? () => _confirmDeleteOrder(filtered[i])
                                          : null,
                                    ),
                                  )
                            : _support.isEmpty
                                ? _emptyList(tr('od_no_support'))
                                : ListView.separated(
                                    padding: const EdgeInsets.all(16),
                                    itemCount: _support.length,
                                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                                    itemBuilder: (context, i) => _SupportCard(row: _support[i]),
                                  ),
                      ),
          ),
        ],
      ),
    );
  }

  Widget _emptyList(String msg) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        const SizedBox(height: 120),
        const Icon(Icons.inbox_outlined, size: 56, color: Colors.grey),
        const SizedBox(height: 12),
        Center(child: Text(msg, style: const TextStyle(color: Colors.grey))),
      ],
    );
  }
}

class _SupportCard extends StatelessWidget {
  final Map<String, dynamic> row;
  const _SupportCard({required this.row});

  @override
  Widget build(BuildContext context) {
    final tr = Provider.of<LanguageProvider>(context).tr;
    final status = row['status']?.toString() ?? 'open';
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [BoxShadow(blurRadius: 6, color: Colors.black12, offset: Offset(0, 2))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${tr('od_order')} #${row['order_id']} \u00b7 ${row['issue_type']?.toString().replaceAll('_', ' ').toUpperCase()}',
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: status == 'open' ? const Color(0xFFF59E0B).withValues(alpha: 0.15) : const Color(0xFF16A34A).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(status,
                    style: TextStyle(
                      color: status == 'open' ? const Color(0xFFB45309) : const Color(0xFF16A34A),
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    )),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(row['message']?.toString() ?? '', style: const TextStyle(fontSize: 13)),
          if (row['customer_phone']?.toString().isNotEmpty == true) ...[
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => ContactUtils.callPhone(row['customer_phone'].toString()),
                icon: const Icon(Icons.call, size: 16),
                label: const Text('Call'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Colour for an order status across the owner's order views: delivered is
/// green, failed/rejected/cancelled red, and anything still in progress amber.
Color _orderStatusColor(String status) {
  if (status == OrderStatus.delivered) return const Color(0xFF16A34A);
  if (OrderStatus.isActive(status)) return const Color(0xFFF59E0B);
  return const Color(0xFFEF4444);
}

class _OwnerOrderCard extends StatelessWidget {
  final GroceryOrder order;
  final VoidCallback onTap;
  final VoidCallback? onDelete;
  const _OwnerOrderCard({required this.order, required this.onTap, this.onDelete});

  @override
  Widget build(BuildContext context) {
    final statusColor = _orderStatusColor(order.status);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(16),
          boxShadow: const [BoxShadow(blurRadius: 6, color: Colors.black12, offset: Offset(0, 2))],
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(order.orderNo.isNotEmpty ? order.orderNo : 'Order #${order.id}',
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  Text('${order.customerName} \u00b7 ${order.customerPhone}',
                      style: TextStyle(fontSize: 12, color: Colors.grey[700])),
                  const SizedBox(height: 4),
                  Text('${order.items.length} items \u00b7 ${_time(order.createdAt)}',
                      style: TextStyle(fontSize: 12, color: Colors.grey[600])),
                ],
              ),
            ),
            if (onDelete != null) ...[
              IconButton(
                onPressed: onDelete,
                icon: const Icon(Icons.delete_outline, size: 20, color: Color(0xFFEF4444)),
                tooltip: 'Delete',
              ),
              const SizedBox(width: 4),
            ],
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    OrderStatus.labelKey(order.status).replaceAll('_', ' ').toUpperCase(),
                    style: TextStyle(
                      color: statusColor,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text('\u20B9${order.total.toStringAsFixed(0)}',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: statusColor)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _time(DateTime d) {
    final hh = d.hour.toString().padLeft(2, '0');
    final mm = d.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }
}

/// Single order management: actions + optional item review.
class GroceryOwnerOrderDetailScreen extends StatefulWidget {
  final int orderId;
  final GroceryStore store;

  /// When set ('accept' / 'reject'), the matching action flow is started
  /// automatically once the order loads — used when the owner taps a button on
  /// a new-order hover toast.
  final String? initialAction;

  const GroceryOwnerOrderDetailScreen({
    super.key,
    required this.orderId,
    required this.store,
    this.initialAction,
  });

  @override
  State<GroceryOwnerOrderDetailScreen> createState() => _GroceryOwnerOrderDetailScreenState();
}

class _GroceryOwnerOrderDetailScreenState extends State<GroceryOwnerOrderDetailScreen> {
  GroceryOrder? _order;
  bool _loading = true;
  bool _busy = false;
  bool _initialActionHandled = false;
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    _load();
    _poll = Timer.periodic(const Duration(seconds: 10), (_) => _load(silent: true));
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) setState(() => _loading = true);
    try {
      final order = await GroceryService.fetchOrderDetail(widget.orderId);
      if (!mounted) return;
      setState(() {
        _order = order;
        _loading = false;
      });
      _maybeRunInitialAction();
    } catch (_) {
      if (mounted && !silent) setState(() => _loading = false);
    }
  }

  /// If we arrived from a new-order toast (Accept / Reject button), start that
  /// action once the order has loaded — but only if the status still allows it.
  void _maybeRunInitialAction() {
    if (_initialActionHandled) return;
    final action = widget.initialAction;
    final order = _order;
    if (action == null || order == null) return;
    _initialActionHandled = true;
    if (!OrderStatus.staffActions(order.status).contains(action)) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _handleAction(action);
    });
  }

  Future<void> _run(String action, {String note = '', String name = '', String phone = ''}) async {
    setState(() => _busy = true);
    try {
      await GroceryService.advanceStatus(
        widget.orderId,
        action,
        note: note,
        deliveryName: name,
        deliveryPhone: phone,
      );
      if (!mounted) return;
      setState(() => _busy = false);
      await _load();
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      _showError(e);
    }
  }

  Future<void> _retryRefund() async {
    final order = _order;
    if (order == null) return;
    setState(() => _busy = true);
    try {
      await RazorpayService.refundGroceryOrder(orderId: '${order.id}');
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(duration: const Duration(seconds: 3), content: Text('Refund of \u20B9${order.refundAmount.toStringAsFixed(0)} processed'), behavior: SnackBarBehavior.floating),
      );
      await _load();
    } on RazorpayException catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(duration: const Duration(seconds: 3), content: Text(e.message), backgroundColor: const Color(0xFFEF4444)),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
    }
  }

  Future<void> _confirmDelete() async {
    final tr = Provider.of<LanguageProvider>(context, listen: false).tr;
    final order = _order;
    final label = order != null && order.orderNo.isNotEmpty ? order.orderNo : 'Order #${widget.orderId}';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('od_delete_order')),
        content: Text('${tr('od_delete_order_confirm')} #$label?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('cancel'))),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tr('od_delete'), style: const TextStyle(color: Color(0xFFEF4444), fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _busy = true);
    try {
      await GroceryService.deleteOrder(widget.orderId);
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      _showError(e);
    }
  }

  void _showError(Object e) {
    final tr = Provider.of<LanguageProvider>(context, listen: false).tr;
    String msg = e is GroceryException && GroceryService.errorKeyFor(e.code) != null
        ? tr(GroceryService.errorKeyFor(e.code)!)
        : tr('error_generic');
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(duration: const Duration(seconds: 3), content: Text(msg), backgroundColor: const Color(0xFFEF4444)),
    );
  }

  // ---- action sheets ----
  Future<void> _simpleConfirm(String action) async {
    final tr = Provider.of<LanguageProvider>(context, listen: false).tr;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(OrderStatus.actionLabelKey(action).replaceAll('_', ' ').toUpperCase()),
        content: Text('${tr('od_confirm_action')} #${widget.orderId}?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('cancel'))),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tr('od_yes'), style: const TextStyle(color: Color(0xFF2563EB), fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
    if (ok == true) await _run(action);
  }

  Future<void> _noteAction(String action) async {
    final tr = Provider.of<LanguageProvider>(context, listen: false).tr;
    final ctrl = TextEditingController();
    final note = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(OrderStatus.actionLabelKey(action).replaceAll('_', ' ').toUpperCase()),
        content: TextField(
          controller: ctrl,
          maxLines: 3,
          decoration: InputDecoration(hintText: tr('od_reason_optional'), border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('cancel'))),
          TextButton(onPressed: () => Navigator.pop(ctx, ctrl.text.trim()), child: Text(tr('od_yes'))),
        ],
      ),
    );
    if (note != null) await _run(action, note: note);
  }

  /// Rejecting requires a mandatory reason shown to the customer.
  Future<void> _rejectAction() async {
    final tr = Provider.of<LanguageProvider>(context, listen: false).tr;
    final ctrl = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(tr('od_action_reject')),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(tr('od_rejection_reason_required'), style: const TextStyle(fontSize: 13)),
              const SizedBox(height: 10),
              TextField(
                controller: ctrl,
                maxLines: 3,
                autofocus: true,
                decoration: InputDecoration(
                  hintText: tr('od_rejection_reason_hint'),
                  border: const OutlineInputBorder(),
                  prefixIcon: const Icon(Icons.report_problem_outlined, size: 20),
                ),
                onChanged: (_) => setState(() {}),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('cancel'))),
            TextButton(
              onPressed: ctrl.text.trim().isEmpty
                  ? null
                  : () => Navigator.pop(ctx, ctrl.text.trim()),
              child: Text(
                tr('od_confirm_reject'),
                style: const TextStyle(color: Color(0xFFEF4444), fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      ),
    );
    if (reason != null && reason.isNotEmpty) await _run('reject', note: reason);
  }

  Future<void> _deliveryAction() async {
    final tr = Provider.of<LanguageProvider>(context, listen: false).tr;
    final order = _order;

    // Partner-first flow: the partner who accepted the order is the delivery
    // person. Don't ask the store to re-type — show the assigned partner's
    // contact and confirm, so the right number reaches the customer too.
    if (order != null && order.hasDeliveryPartner) {
      final partnerName = order.deliveryPartnerName.isNotEmpty
          ? order.deliveryPartnerName
          : order.delivery.deliveryPersonName;
      final partnerPhone = order.deliveryPartnerPhone.isNotEmpty
          ? order.deliveryPartnerPhone
          : order.delivery.deliveryPersonPhone;
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(tr('od_out_for_delivery')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(tr('od_delivery_partner'),
                  style: const TextStyle(fontSize: 12.5, color: Colors.grey)),
              const SizedBox(height: 4),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '$partnerName${partnerPhone.isNotEmpty ? ' \u00b7 $partnerPhone' : ''}',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                  if (partnerPhone.isNotEmpty)
                    IconButton(
                      onPressed: () => ContactUtils.callPhone(partnerPhone),
                      icon: const Icon(Icons.call, color: Color(0xFF2563EB)),
                    ),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('cancel'))),
            TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('od_yes'))),
          ],
        ),
      );
      if (ok == true) {
        await _run('out_for_delivery', name: partnerName, phone: partnerPhone);
      }
      return;
    }

    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final res = await showDialog<Map<String, String>>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('od_out_for_delivery')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: nameCtrl, decoration: InputDecoration(hintText: tr('od_delivery_person'), border: OutlineInputBorder(), prefixIcon: const Icon(Icons.person))),
            const SizedBox(height: 10),
            TextField(controller: phoneCtrl, decoration: InputDecoration(hintText: tr('od_delivery_person_phone'), border: OutlineInputBorder(), prefixIcon: const Icon(Icons.phone)), keyboardType: TextInputType.phone),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('cancel'))),
          TextButton(onPressed: () => Navigator.pop(ctx, {'name': nameCtrl.text.trim(), 'phone': phoneCtrl.text.trim()}), child: Text(tr('od_yes'))),
        ],
      ),
    );
    if (res != null) {
      await _run('out_for_delivery', name: res['name'] ?? '', phone: res['phone'] ?? '');
    }
  }

  Future<void> _reviewItems() async {
    final order = _order;
    if (order == null) return;
    final result = await Navigator.push<Map<String, dynamic>?>(
      context,
      MaterialPageRoute(builder: (_) => ItemReviewScreen(order: order)),
    );
    if (result == null || !mounted) return;

    final refundAmount = (result['refund_amount'] as num?)?.toDouble() ?? 0;
    String msg = 'Items reviewed: ${result['status']}';
    if (result['refund_pending'] == true && refundAmount > 0) {
      msg = 'Item(s) rejected. Refund of \u20B9${refundAmount.toStringAsFixed(0)} initiated.';
      try {
        await RazorpayService.refundGroceryOrder(orderId: '${order.id}');
        msg = 'Item(s) rejected. Refund of \u20B9${refundAmount.toStringAsFixed(0)} processed.';
      } on RazorpayException catch (e) {
        msg = 'Item(s) rejected. Refund pending: ${e.message}';
      } catch (_) {
        msg = 'Item(s) rejected. Refund will be retried automatically.';
      }
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(duration: const Duration(seconds: 4), content: Text(msg), behavior: SnackBarBehavior.floating),
    );
    _load();
  }

  static String _human(String s) => s.replaceAll('_', ' ').toLowerCase();

  /// The single most likely next step for the store, shown as a big primary
  /// button. Everything else stays as a lighter secondary action.
  static String? _primaryAction(String status) {
    switch (status) {
      case OrderStatus.pending:
        return 'accept';
      case OrderStatus.accepted:
      case OrderStatus.deliveryConfirmed:
      case OrderStatus.preparing:
        return 'mark_packed';
      case OrderStatus.packed:
        return 'out_for_delivery';
      case OrderStatus.outForDelivery:
        return 'delivered';
      default:
        return null;
    }
  }

  static bool _actionIsDestructive(String action) =>
      action == 'delivery_failed' || action == 'reject';

  static Color _actionColor(String action) {
    switch (action) {
      case 'accept':
      case 'delivered':
        return const Color(0xFF16A34A);
      case 'out_for_delivery':
        return const Color(0xFF7C3AED);
      default:
        return const Color(0xFF2563EB);
    }
  }

  Widget _buildActionPanel(String Function(String) tr, GroceryOrder order) {
    final primary = _primaryAction(order.status);
    final secondary = OrderStatus.staffActions(order.status)
        .where((a) => a != primary)
        .toList();
    final canReview = order.status == OrderStatus.accepted ||
        order.status == OrderStatus.deliveryConfirmed ||
        order.status == OrderStatus.preparing;
    final showRefund = order.refundPending;
    final hasSecondary = secondary.isNotEmpty || canReview || showRefund;

    if (primary == null && !hasSecondary) return const SizedBox.shrink();

    final secondaryStyle = RoundedRectangleBorder(borderRadius: BorderRadius.circular(12));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(tr('od_order_actions'),
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
        const SizedBox(height: 10),
        if (primary != null)
          SizedBox(
            height: 52,
            child: FilledButton.icon(
              onPressed: _busy ? null : () => _handleAction(primary),
              icon: Icon(_actionIcon(primary), size: 20),
              label: Text(
                tr(OrderStatus.actionLabelKey(primary)),
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
              ),
              style: FilledButton.styleFrom(
                backgroundColor: _actionColor(primary),
                foregroundColor: Colors.white,
                shape: secondaryStyle,
              ),
            ),
          ),
        if (primary != null && hasSecondary) const SizedBox(height: 12),
        if (hasSecondary)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (canReview)
                OutlinedButton.icon(
                  onPressed: _busy ? null : _reviewItems,
                  icon: const Icon(Icons.checklist, size: 18),
                  label: Text(tr('od_review_items')),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFFB45309),
                    side: const BorderSide(color: Color(0xFFB45309)),
                    shape: secondaryStyle,
                  ),
                ),
              for (final action in secondary)
                OutlinedButton.icon(
                  onPressed: _busy ? null : () => _handleAction(action),
                  icon: Icon(_actionIcon(action), size: 18),
                  label: Text(tr(OrderStatus.actionLabelKey(action))),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _actionIsDestructive(action)
                        ? const Color(0xFFEF4444)
                        : const Color(0xFF2563EB),
                    side: BorderSide(
                      color: _actionIsDestructive(action)
                          ? const Color(0xFFEF4444)
                          : const Color(0xFF2563EB),
                    ),
                    shape: secondaryStyle,
                  ),
                ),
              if (showRefund)
                OutlinedButton.icon(
                  onPressed: _busy ? null : _retryRefund,
                  icon: const Icon(Icons.currency_rupee, size: 18),
                  label: Text(tr('od_retry_refund')),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF16A34A),
                    side: const BorderSide(color: Color(0xFF16A34A)),
                    shape: secondaryStyle,
                  ),
                ),
            ],
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final tr = Provider.of<LanguageProvider>(context).tr;
    final order = _order;
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Text(order?.orderNo.isNotEmpty == true ? order!.orderNo : 'Order #${widget.orderId}'),
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          if (GroceryService.isAdmin && order != null)
            IconButton(
              onPressed: _busy ? null : _confirmDelete,
              tooltip: 'Delete',
              icon: const Icon(Icons.delete_outline),
            ),
        ],
      ),
      body: _loading
          ? const OneDistrictBagLoaderScreen()
          : order == null
              ? const Center(child: Text('Order not found'))
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.surface,
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: const [BoxShadow(blurRadius: 6, color: Colors.black12, offset: Offset(0, 2))],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(_human(order.status).toUpperCase(),
                                style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: _orderStatusColor(order.status))),
                            const SizedBox(height: 8),
                            _kv(context, tr('od_customer'), '${order.customerName} \u00b7 ${order.customerPhone}'),
                            _kv(context, tr('od_order_type'), order.orderType),
                            _kv(context, tr('delivery_address'), order.deliveryAddress),
                            _kv(context, tr('payment_method'), order.paymentMethod.toUpperCase()),
                            _kv(context, tr('total'), '\u20B9${order.total.toStringAsFixed(0)}'),
                            if (order.hasDeliveryPartner)
                              Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    SizedBox(
                                      width: 120,
                                      child: Text(tr('od_delivery_partner'),
                                          style: TextStyle(fontSize: 12.5, color: Colors.grey[700])),
                                    ),
                                    Expanded(
                                      child: Text(
                                        '${order.deliveryPartnerName}'
                                        '${order.deliveryPartnerPhone.isNotEmpty ? ' \u00b7 ${order.deliveryPartnerPhone}' : ''}',
                                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                                      ),
                                    ),
                                    if (order.deliveryPartnerPhone.isNotEmpty)
                                      GestureDetector(
                                        onTap: () => ContactUtils.callPhone(order.deliveryPartnerPhone),
                                        child: const Padding(
                                          padding: EdgeInsets.only(left: 6),
                                          child: Icon(Icons.call, size: 18, color: Color(0xFF2563EB)),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            if (order.hasRefund)
                              _kv(context, tr('od_refund_initiated'),
                                  '\u20B9${order.refundAmount.toStringAsFixed(0)} \u00b7 ${order.refundStatus}'),
                            if (order.delayReason.isNotEmpty)
                              _kv(context, tr('od_delay_note'), order.delayReason),
                            if (order.rejectionReason.isNotEmpty)
                              _kv(context, tr('od_rejected_reason'), order.rejectionReason),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      if (order.awaitingStoreApprovalWithPartner) ...[
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEFF6FF),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: const Color(0xFF2563EB)),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(Icons.delivery_dining, color: Color(0xFF2563EB)),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      tr('od_partner_ready'),
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFF1E40AF),
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${order.deliveryPartnerName}'
                                      '${order.deliveryPartnerPhone.isNotEmpty ? ' \u00b7 ${order.deliveryPartnerPhone}' : ''}'
                                      '\n${tr('od_partner_ready_note')}',
                                      style: const TextStyle(fontSize: 12.5, color: Color(0xFF1E3A8A)),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                      ],
                      for (final item in order.items)
                        _ReviewItemRow(item: item),
                      const SizedBox(height: 14),
                      _buildActionPanel(tr, order),
                      const SizedBox(height: 16),
                      Text(tr('od_timeline'), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      for (final h in order.history.reversed)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(Icons.circle, size: 8, color: const Color(0xFF2563EB)),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  '${_human(h.toStatus)} \u00b7 ${h.changedByRole}',
                                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                                ),
                              ),
                              Text(
                                '${h.createdAt.hour.toString().padLeft(2, '0')}:${h.createdAt.minute.toString().padLeft(2, '0')}',
                                style: TextStyle(fontSize: 12, color: Colors.grey),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
    );
  }

  Widget _kv(BuildContext context, String k, String v) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(k, style: TextStyle(fontSize: 12.5, color: Colors.grey[700])),
          ),
          Expanded(child: Text(v, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600))),
        ],
      ),
    );
  }

  IconData _actionIcon(String action) {
    switch (action) {
      case 'accept':
        return Icons.check_circle_outline;
      case 'reject':
        return Icons.cancel_outlined;
      case 'mark_packed':
        return Icons.inventory_2_outlined;
      case 'out_for_delivery':
        return Icons.delivery_dining_outlined;
      case 'delivered':
        return Icons.task_alt;
      case 'delivery_failed':
        return Icons.report_gmailerrorred;
      case 'add_delay':
        return Icons.schedule;
      default:
        return Icons.circle;
    }
  }

  void _handleAction(String action) {
    switch (action) {
      case 'accept':
        _simpleConfirm('accept');
      case 'reject':
        _rejectAction();
      case 'mark_packed':
        _simpleConfirm('mark_packed');
      case 'out_for_delivery':
        _deliveryAction();
      case 'delivered':
        _simpleConfirm('delivered');
      case 'delivery_failed':
        _noteAction('delivery_failed');
      case 'add_delay':
        _noteAction('add_delay');
      default:
        break;
    }
  }
}

class _ReviewItemRow extends StatelessWidget {
  final OrderItem item;
  const _ReviewItemRow({required this.item});

  @override
  Widget build(BuildContext context) {
    final shown = _human(item.availability);
    final color = item.availability == 'replacement_proposed'
        ? const Color(0xFFF59E0B)
        : item.availability == 'unavailable'
            ? const Color(0xFFEF4444)
            : const Color(0xFF16A34A);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(14),
        boxShadow: const [BoxShadow(blurRadius: 4, color: Colors.black12, offset: Offset(0, 1))],
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(item.productName, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
          ),
          const SizedBox(width: 8),
          Row(
            children: [
              Text('${item.qty} \u00d7 ', style: const TextStyle(fontSize: 12.5)),
              // No MRP on an order line -- the price was frozen at purchase time
              // -- so this renders as a plain single price.
              GroceryPrice(
                price: item.priceAtOrder,
                priceSize: 12.5,
                priceWeight: FontWeight.w400,
              ),
            ],
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(6)),
            child: Text(shown, style: TextStyle(color: color, fontSize: 10.5, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  String _human(String s) => s.replaceAll('_', ' ').toLowerCase();
}

/// Staff marks per-item availability. Rejecting a line (out of stock) removes
/// it from the order; the order proceeds with the remaining items and any
/// overpayment is refunded automatically.
class ItemReviewScreen extends StatefulWidget {
  final GroceryOrder order;
  const ItemReviewScreen({super.key, required this.order});

  @override
  State<ItemReviewScreen> createState() => _ItemReviewScreenState();
}

class _ItemReviewScreenState extends State<ItemReviewScreen> {
  final Map<int, bool> _available = {};
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    for (final it in widget.order.items) {
      _available[it.id] =
          it.availability != 'unavailable' && it.availability != 'removed';
    }
  }

  /// Value of the lines the store is rejecting (rough preview of the refund).
  double get _rejectedValue {
    double sum = 0;
    for (final it in widget.order.items) {
      if (_available[it.id] != true) sum += it.priceAtOrder * it.qty;
    }
    return sum;
  }

  int get _rejectedCount =>
      widget.order.items.where((it) => _available[it.id] != true).length;

  Future<void> _submit() async {
    if (_submitting) return;
    setState(() => _submitting = true);
    try {
      final payload = widget.order.items
          .map((it) => {'item_id': it.id, 'available': _available[it.id] ?? true})
          .toList();
      final res = await GroceryService.reviewItems(widget.order.id, payload);
      if (!mounted) return;
      Navigator.pop(context, Map<String, dynamic>.from(res));
    } catch (e) {
      if (!mounted) return;
      setState(() => _submitting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(duration: const Duration(seconds: 3), content: Text(userErrorMessage(e)), backgroundColor: const Color(0xFFEF4444)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Text(OrderStatus.actionLabelKey('review').replaceAll('_', ' ').toUpperCase()),
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          for (final item in widget.order.items)
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                borderRadius: BorderRadius.circular(14),
                boxShadow: const [BoxShadow(blurRadius: 4, color: Colors.black12, offset: Offset(0, 1))],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text(item.productName, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold))),
                      Text('${item.qty} \u00d7', style: const TextStyle(fontSize: 13)),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      ChoiceChip(
                        label: const Text('Available'),
                        selected: _available[item.id] == true,
                        onSelected: (_) => setState(() => _available[item.id] = true),
                        selectedColor: const Color(0xFF16A34A),
                        labelStyle: TextStyle(color: _available[item.id] == true ? Colors.white : Theme.of(context).colorScheme.onSurface, fontSize: 12),
                        showCheckmark: false,
                      ),
                      const SizedBox(width: 8),
                      ChoiceChip(
                        label: const Text('Not available'),
                        selected: _available[item.id] == false,
                        onSelected: (_) => setState(() => _available[item.id] = false),
                        selectedColor: const Color(0xFFEF4444),
                        labelStyle: TextStyle(fontSize: 12, color: _available[item.id] == false ? Colors.white : Theme.of(context).colorScheme.onSurface),
                        showCheckmark: false,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          if (_rejectedCount > 0) ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF3C7),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFF59E0B)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.info_outline, color: Color(0xFF92400E), size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '$_rejectedCount item(s) will be removed. The order will proceed with the rest and \u20B9${_rejectedValue.toStringAsFixed(0)} will be refunded to the customer.',
                      style: const TextStyle(fontSize: 12.5, color: Color(0xFF92400E)),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          const SizedBox(height: 12),
          SizedBox(
            height: 50,
            child: ElevatedButton.icon(
              onPressed: _submitting ? null : _submit,
              icon: _submitting
                  ? const SizedBox(width: 18, height: 18, child: OneDistrictThreeDotLoader(color: Colors.white))
                  : const Icon(Icons.check),
              label: const Text('Save & Proceed', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2563EB),
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}