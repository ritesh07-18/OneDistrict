import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:onedistrict/l10n/language_provider.dart';
import 'package:onedistrict/features/grocery/services/grocery_service.dart';
import 'package:onedistrict/core/utils/contact_utils.dart';
import 'package:onedistrict/core/utils/error_message.dart';
import 'package:onedistrict/core/widgets/one_district_bag_loader.dart';
import 'package:onedistrict/features/grocery/models/grocery_models.dart';
import 'package:onedistrict/features/grocery/widgets/grocery_price_text.dart';
import 'package:onedistrict/features/grocery/models/grocery_order_status.dart';
import 'package:onedistrict/features/grocery/screens/edit_order_screen.dart';
import 'package:onedistrict/features/grocery/screens/support_request_screen.dart';
import 'package:onedistrict/features/grocery/screens/grocery_invoice_screen.dart';
import 'package:onedistrict/core/utils/seo_tags.dart';
import 'package:onedistrict/core/utils/page_seo.dart';

class OrderTrackingScreen extends StatefulWidget {
  final int orderId;
  const OrderTrackingScreen({super.key, required this.orderId});

  @override
  State<OrderTrackingScreen> createState() => _OrderTrackingScreenState();
}

class _OrderTrackingScreenState extends State<OrderTrackingScreen> with WidgetsBindingObserver {
  GroceryOrder? _order;
  bool _loading = true;
  String _loadError = '';
  bool _busy = false;
  Timer? _pollTimer;
  bool _visible = true;

  @override
  void initState() {
    super.initState();
    final orderSeo = PageSeo.orderTrack('${widget.orderId}');
    seo.set(
      title: orderSeo.title,
      description: orderSeo.description,
      keywords: orderSeo.keywords,
    );
    WidgetsBinding.instance.addObserver(this);
    _load();
    _pollTimer = Timer.periodic(const Duration(seconds: 30), (_) => _load(silent: true));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _visible = state == AppLifecycleState.resumed;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pollTimer?.cancel();
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    if (!_visible) return;
    if (silent && _order != null) {
      final terminal = _order!.status == OrderStatus.delivered ||
          _order!.status == OrderStatus.failed ||
          _order!.status == OrderStatus.rejected ||
          _order!.status == OrderStatus.cancelled;
      if (terminal) _pollTimer?.cancel();
    }
    if (!silent) setState(() { _loading = true; });
    try {
      final order = await GroceryService.fetchOrderDetail(widget.orderId);
      if (!mounted) return;
      final reachedTerminal = order.status == OrderStatus.delivered ||
          order.status == OrderStatus.failed ||
          order.status == OrderStatus.rejected ||
          order.status == OrderStatus.cancelled;
      setState(() {
        _order = order;
        _loading = false;
        _loadError = '';
      });
      if (reachedTerminal) _pollTimer?.cancel();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = userErrorMessage(e);
      });
    }
  }

  Future<void> _confirmOrder(bool accept) async {
    setState(() => _busy = true);
    try {
      final res = await GroceryService.confirmOrder(widget.orderId, accept);
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(duration: const Duration(seconds: 3), 
          content: Text(res['status'] == 'CUSTOMER_CANCELLED'
              ? 'Order cancelled'
              : 'Order confirmed'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      await _load();
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      _showError(e);
    }
  }

  Future<void> _cancelOrder() async {
    final tr = Provider.of<LanguageProvider>(context, listen: false).tr;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(tr('od_cancel_order_title')),
        content: Text(tr('od_cancel_order_confirm')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('cancel'))),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tr('od_cancel_order_yes'), style: const TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _busy = true);
    try {
      await GroceryService.cancelOrder(widget.orderId);
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(duration: Duration(seconds: 3), content: Text('Order cancelled'), behavior: SnackBarBehavior.floating),
      );
      await _load();
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      _showError(e);
    }
  }

  void _showError(Object e) {
    final tr = Provider.of<LanguageProvider>(context, listen: false).tr;
    String msg = tr('error_generic');
    if (e is GroceryException) {
      final key = GroceryService.errorKeyFor(e.code);
      if (key != null) msg = tr(key);
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(duration: const Duration(seconds: 3), content: Text(msg), backgroundColor: const Color(0xFFEF4444)),
    );
  }

  void _call(String phone) {
    if (phone.isEmpty) return;
    ContactUtils.callPhone(phone);
  }

  Future<void> _openSupport() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => SupportRequestScreen(order: _order!)),
    );
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final tr = Provider.of<LanguageProvider>(context).tr;
    final order = _order;
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Text(tr('od_track_order')),
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: _loading
          ? const OneDistrictBagLoaderScreen()
          : _loadError.isNotEmpty && order == null
              ? _ErrorView(message: _loadError, onRetry: _load)
              : RefreshIndicator(
                  onRefresh: _load,
                  child: order == null
                      ? ListView(children: const [])
                      : _buildBody(context, order, tr),
                ),
    );
  }

  Widget _buildBody(BuildContext context, GroceryOrder order, String Function(String) tr) {
    final isTerminal =
        order.status == OrderStatus.delivered ||
        order.status == OrderStatus.failed ||
        order.status == OrderStatus.rejected ||
        order.status == OrderStatus.cancelled;

    // The delivery contact is the partner who accepted the order. Prefer the
    // details captured when the store dispatched it, and fall back to the
    // assigned-partner fields on the order so the customer always sees the
    // right person even if the store left the dispatch form blank.
    final deliveryName = order.delivery.deliveryPersonName.isNotEmpty
        ? order.delivery.deliveryPersonName
        : order.deliveryPartnerName;
    final deliveryPhone = order.delivery.deliveryPersonPhone.isNotEmpty
        ? order.delivery.deliveryPersonPhone
        : order.deliveryPartnerPhone;
    final underway = order.status == OrderStatus.outForDelivery ||
        order.status == OrderStatus.delivered ||
        order.status == OrderStatus.failed;
    final showDeliveryContact = (underway ||
            order.delivery.deliveryPersonName.isNotEmpty ||
            order.delivery.deliveryPersonPhone.isNotEmpty) &&
        (deliveryName.isNotEmpty || deliveryPhone.isNotEmpty);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(16),
            boxShadow: const [BoxShadow(blurRadius: 8, color: Colors.black12, offset: Offset(0, 2))],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      order.orderNo.isNotEmpty ? order.orderNo : 'Order #${order.id}',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                  ),
                  _StatusChip(status: order.status),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                truncateStatus(status: order.status, tr: tr),
                style: TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.primary),
              ),
              const SizedBox(height: 6),
              Text(
                '${tr('od_eta')}: ${order.storeOperatingStatus == 'closed' ? tr('od_store_closed') : _expectedWindow(order, tr)}',
                style: TextStyle(fontSize: 12, color: Colors.grey[600]),
              ),
              if (order.delayReason.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  '${tr('od_delay_note')}: ${order.delayReason}',
                  style: const TextStyle(fontSize: 12, color: Color(0xFFF59E0B)),
                ),
              ],
              if (order.status == OrderStatus.rejected && order.rejectionReason.isNotEmpty) ...[
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEE2E2),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFEF4444)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.cancel_outlined, color: Color(0xFFDC2626), size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(tr('od_rejected_reason'),
                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF991B1B))),
                            const SizedBox(height: 2),
                            Text(order.rejectionReason,
                                style: const TextStyle(fontSize: 13, color: Color(0xFF7F1D1D))),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),

        if (order.awaitingStoreApprovalWithPartner) ...[
          const SizedBox(height: 14),
          _InfoBanner(
            color: const Color(0xFF2563EB),
            icon: Icons.delivery_dining,
            showSpinner: false,
            title: tr('od_partner_claimed'),
            note: tr('od_partner_claimed_note'),
          ),
        ],

        if (order.status == OrderStatus.accepted && !order.hasDeliveryPartner) ...[
          const SizedBox(height: 14),
          _InfoBanner(
            color: const Color(0xFF2563EB),
            icon: Icons.search,
            showSpinner: true,
            title: tr('od_looking_for_partner'),
            note: tr('od_looking_for_partner_note'),
          ),
        ],

        if ((order.status == OrderStatus.deliveryConfirmed ||
                (order.status == OrderStatus.accepted && order.hasDeliveryPartner)) &&
            !order.awaitingStoreApprovalWithPartner) ...[
          const SizedBox(height: 14),
          _InfoBanner(
            color: const Color(0xFF16A34A),
            icon: Icons.check_circle_outline,
            showSpinner: false,
            title: tr('od_order_confirmed'),
            note: tr('od_order_confirmed_note'),
          ),
        ],

        if ((order.deliveryOtp ?? '').isNotEmpty &&
            (order.status == OrderStatus.deliveryConfirmed ||
                order.status == OrderStatus.packed ||
                order.status == OrderStatus.outForDelivery)) ...[
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFFEEF2FF),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFF4F46E5), width: 1.5),
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.lock_outline, color: Color(0xFF4F46E5), size: 18),
                    const SizedBox(width: 6),
                    Text(
                      tr('od_delivery_otp_title'),
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF3730A3),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  order.deliveryOtp!.split('').join('  '),
                  style: const TextStyle(
                    fontSize: 34,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 2,
                    color: Color(0xFF312E81),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  tr('od_delivery_otp_note'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 12.5, color: Color(0xFF3730A3)),
                ),
              ],
            ),
          ),
        ],

        if (order.needsCustomerReview) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFFEF3C7),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFF59E0B)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tr('od_review_required'), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF92400E))),
                const SizedBox(height: 6),
                Text(
                  tr('od_review_required_note'),
                  style: const TextStyle(fontSize: 13, color: Color(0xFF92400E)),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton(
                        onPressed: _busy ? null : () => _confirmOrder(true),
                        style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2563EB), foregroundColor: Colors.white),
                        child: Text(tr('od_accept_order')),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _busy ? null : () => _confirmOrder(false),
                        style: OutlinedButton.styleFrom(foregroundColor: const Color(0xFFEF4444)),
                        child: Text(tr('od_reject_order')),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],

        const SizedBox(height: 18),
        Text(tr('od_order_status'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        const SizedBox(height: 10),
        _Timeline(order: order),

        const SizedBox(height: 18),
        Text(tr('od_items'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        for (final item in order.items)
          _OrderItemRow(item: item),

        const SizedBox(height: 18),
        _PriceCard(order: order),

        if (order.hasRefund) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFDCFCE7),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFF16A34A)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.currency_rupee, color: Color(0xFF16A34A), size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${order.refundStatus == 'processed' ? tr('od_refund_processed') : order.refundStatus == 'failed' ? tr('od_refund_pending') : tr('od_refund_initiated')} \u00b7 \u20B9${order.refundAmount.toStringAsFixed(0)}',
                        style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: Color(0xFF166534)),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        tr('od_refund_note'),
                        style: const TextStyle(fontSize: 12, color: Color(0xFF166534)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],

        if (order.status != OrderStatus.awaitingPayment) ...[
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 46,
            child: OutlinedButton.icon(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => GroceryInvoiceScreen(order: order),
                ),
              ),
              icon: const Icon(Icons.receipt_long_outlined, size: 18),
              label: Text(tr('od_tax_invoice')),
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFF2563EB),
                side: const BorderSide(color: Color(0xFF2563EB)),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
            ),
          ),
        ],

        if (showDeliveryContact) ...[
          const SizedBox(height: 14),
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
                Text(tr('od_delivery_partner'), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '$deliveryName${deliveryPhone.isNotEmpty ? ' \u00b7 $deliveryPhone' : ''}',
                        style: const TextStyle(fontSize: 13),
                      ),
                    ),
                    if (deliveryPhone.isNotEmpty)
                      IconButton(
                        onPressed: () => _call(deliveryPhone),
                        icon: const Icon(Icons.call, color: Color(0xFF2563EB)),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],

        const SizedBox(height: 14),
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
              Text(tr('od_delivery_address'), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              Text(order.deliveryAddress, style: const TextStyle(fontSize: 13)),
              if (order.deliveryLandmark.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text('${tr('od_landmark')}: ${order.deliveryLandmark}', style: TextStyle(fontSize: 12, color: Colors.grey[600])),
              ],
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _openSupport(),
                      icon: const Icon(Icons.support_agent, size: 18),
                      label: Text(tr('od_support')),
                      style: OutlinedButton.styleFrom(foregroundColor: const Color(0xFF2563EB)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _call(order.customerPhone),
                      icon: const Icon(Icons.call, size: 18),
                      label: Text(tr('od_call')),
                      style: OutlinedButton.styleFrom(foregroundColor: const Color(0xFF2563EB)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        if (!isTerminal) ...[
          const SizedBox(height: 24),
          if (order.canEdit)
            SizedBox(
              width: double.infinity,
              height: 48,
              child: OutlinedButton.icon(
                onPressed: _busy ? null : _openEdit,
                icon: const Icon(Icons.edit),
                label: Text(tr('od_edit_order')),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF2563EB),
                  side: const BorderSide(color: Color(0xFF2563EB)),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
              ),
            ),
          if (order.canEdit || order.canCancel) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: OutlinedButton.icon(
                onPressed: _busy ? null : _cancelOrder,
                icon: const Icon(Icons.cancel_outlined),
                label: Text(tr('od_cancel_order')),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFFEF4444),
                  side: const BorderSide(color: Color(0xFFEF4444)),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
              ),
            ),
          ],
        ],
        const SizedBox(height: 20),
      ],
    );
  }

  String _expectedWindow(GroceryOrder order, String Function(String) tr) {
    // The backend promises delivery 30 minutes after the order is placed and
    // pushes that forward 10 minutes every time the store adds a delay.
    final eta = order.estimatedDeliveryAt;
    if (eta == null) {
      final hours = order.orderType == 'large' ? 24 : 6;
      return '${tr('od_within')} ~$hours ${tr('od_hours')}';
    }
    final mins = eta.difference(DateTime.now()).inMinutes;
    if (mins <= 0) return tr('od_arriving_now');
    if (mins < 60) {
      final base = '${tr('od_within')} ~$mins ${tr('od_minutes')}';
      return order.delayMinutes > 0
          ? '$base (+${order.delayMinutes} ${tr('od_minutes')})'
          : base;
    }
    final hh = eta.hour.toString().padLeft(2, '0');
    final mm = eta.minute.toString().padLeft(2, '0');
    return '~$hh:$mm';
  }

  String truncateStatus({required String status, required String Function(String) tr}) {
    final human = status.replaceAll('_', ' ').toLowerCase();
    final key = OrderStatus.labelKey(status);
    final label = tr('od_status_$key');
    return label.startsWith('od_status_') ? human : label;
  }

  Future<void> _openEdit() async {
    if (_order == null) return;
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => EditOrderScreen(order: _order!)),
    );
    _load();
  }
}

class _StatusChip extends StatelessWidget {
  final String status;
  const _StatusChip({required this.status});

  @override
  Widget build(BuildContext context) {
    final base = status == OrderStatus.waiting
        ? const Color(0xFFF59E0B)
        : status == OrderStatus.failed || status == OrderStatus.cancelled || status == OrderStatus.rejected
            ? const Color(0xFFEF4444)
            : const Color(0xFF16A34A);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: base.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        OrderStatus.labelKey(status).replaceAll('_', ' ').toUpperCase(),
        style: TextStyle(color: base, fontSize: 11, fontWeight: FontWeight.bold),
      ),
    );
  }
}

class _InfoBanner extends StatelessWidget {
  final Color color;
  final IconData icon;
  final bool showSpinner;
  final String title;
  final String note;
  const _InfoBanner({
    required this.color,
    required this.icon,
    required this.showSpinner,
    required this.title,
    required this.note,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color),
      ),
      child: Row(
        children: [
          if (showSpinner)
            SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2, color: color),
            )
          else
            Icon(icon, color: color, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: color)),
                const SizedBox(height: 2),
                Text(note, style: TextStyle(fontSize: 12.5, color: color)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Timeline extends StatelessWidget {
  final GroceryOrder order;
  const _Timeline({required this.order});

  @override
  Widget build(BuildContext context) {
    final status = order.status;
    final isFailed = status == OrderStatus.failed;
    final isCancelled = status == OrderStatus.rejected || status == OrderStatus.cancelled;
    final currentStep = OrderStatus.stepOf(status);
    final steps = OrderStatus.timeline;
    return Column(
      children: [
        for (var i = 0; i < steps.length; i++)
          _TimelineRow(
            label: label(steps[i]),
            done: isFailed ? currentStep > i : currentStep >= i,
            active: !isFailed && !isCancelled && currentStep == i && OrderStatus.isActive(status),
            last: i == steps.length - 1,
          ),
      ],
    );
  }

  String label(String s) {
    final map = {
      OrderStatus.accepted: 'Accepted',
      OrderStatus.deliveryConfirmed: 'Order confirmed',
      OrderStatus.packed: 'Packed',
      OrderStatus.outForDelivery: 'Out for delivery',
      OrderStatus.delivered: 'Delivered',
    };
    return map[s] ?? s;
  }
}

class _TimelineRow extends StatelessWidget {
  final String label;
  final bool done;
  final bool active;
  final bool last;
  const _TimelineRow({required this.label, required this.done, required this.active, required this.last});

  @override
  Widget build(BuildContext context) {
    final color = done ? const Color(0xFF2563EB) : Colors.grey.shade300;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 26,
            child: Column(
              children: [
                Container(
                  width: 18,
                  height: 18,
                  margin: const EdgeInsets.symmetric(vertical: 2),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: done ? color : Colors.transparent,
                    border: Border.all(color: color, width: 2),
                  ),
                  child: done
                      ? const Icon(Icons.check, color: Colors.white, size: 12)
                      : null,
                ),
                if (!last)
                  Expanded(
                    child: Container(
                      width: 2,
                      color: done ? color : Colors.grey.shade300,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Padding(
            padding: const EdgeInsets.only(top: 1, bottom: 12),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: done ? FontWeight.bold : FontWeight.w500,
                color: done ? Theme.of(context).colorScheme.onSurface : Colors.grey[500],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OrderItemRow extends StatelessWidget {
  final OrderItem item;
  const _OrderItemRow({required this.item});

  @override
  Widget build(BuildContext context) {
    final replaced = item.availability == 'replaced';
    final unavailable = item.availability == 'unavailable' || item.availability == 'removed';
    final proposed = item.availability == 'replacement_proposed';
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
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.displayName,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    decoration: unavailable ? TextDecoration.lineThrough : TextDecoration.none,
                    color: unavailable ? Colors.grey : null,
                  ),
                ),
                const SizedBox(height: 4),
                if (replaced)
                  Text(
                    'Replaced: ${item.unit.isEmpty ? '' : item.unit} \u00b7 ${item.replacementName}',
                    style: const TextStyle(fontSize: 12, color: Color(0xFF2563EB)),
                  )
                else if (proposed)
                  Text(
                    'Replacement pending your approval: ${item.replacementName}',
                    style: const TextStyle(fontSize: 12, color: Color(0xFFF59E0B)),
                  )
                else if (unavailable)
                  Text('Unavailable - removed', style: const TextStyle(fontSize: 12, color: Colors.grey))
                else
                  Row(
                    children: [
                      Text(item.unit.isEmpty ? '' : item.unit, style: const TextStyle(fontSize: 12, color: Colors.grey)),
                    ],
                  ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Row(
                children: [
                  Text('${item.effectiveQty} \u00d7 ',
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                  // No MRP on an order line -- the price was frozen at purchase
                  // time -- so this renders as a plain single price.
                  GroceryPrice(
                    price: item.effectivePrice,
                    priceSize: 13,
                    priceWeight: FontWeight.w600,
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                unavailable
                    ? '-'
                    : '\u20B9${(item.effectivePrice * item.effectiveQty).toStringAsFixed(0)}',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: unavailable ? Colors.grey : const Color(0xFF2563EB)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PriceCard extends StatelessWidget {
  final GroceryOrder order;
  const _PriceCard({required this.order});

  @override
  Widget build(BuildContext context) {
    final tr = Provider.of<LanguageProvider>(context).tr;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [BoxShadow(blurRadius: 6, color: Colors.black12, offset: Offset(0, 2))],
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(tr('subtotal'), style: const TextStyle(fontSize: 13)),
              Text('\u20B9${order.goodsTotal.toStringAsFixed(0)}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(tr('delivery'), style: const TextStyle(fontSize: 13)),
              Text(order.deliveryCharge == 0 ? tr('free') : '\u20B9${order.deliveryCharge.toStringAsFixed(0)}',
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            ],
          ),
          const Divider(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(tr('total'), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
              Text('\u20B9${order.total.toStringAsFixed(0)}',
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF2563EB))),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(tr('payment_method'), style: const TextStyle(fontSize: 12, color: Colors.grey)),
              Text(
                order.paymentMethod == 'cod' ? 'COD' : order.paymentMethod.toUpperCase(),
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const _ErrorView({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final tr = Provider.of<LanguageProvider>(context).tr;
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.error_outline, size: 48, color: Colors.grey),
          const SizedBox(height: 10),
          Text(message, style: const TextStyle(color: Colors.grey)),
          const SizedBox(height: 12),
          FilledButton.icon(onPressed: onRetry, icon: const Icon(Icons.refresh), label: Text(tr('retry'))),
        ],
      ),
    );
  }
}