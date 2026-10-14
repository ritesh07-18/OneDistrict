import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:onedistrict/l10n/language_provider.dart';
import 'package:onedistrict/features/grocery/services/grocery_service.dart';
import 'package:onedistrict/core/utils/error_message.dart';
import 'package:onedistrict/core/widgets/responsive_content.dart';
import 'package:onedistrict/core/widgets/one_district_bag_loader.dart';
import 'package:onedistrict/features/grocery/models/grocery_models.dart';
import 'package:onedistrict/features/grocery/models/grocery_order_status.dart';
import 'package:onedistrict/features/grocery/screens/order_tracking_screen.dart';
import 'package:onedistrict/app/app_router.dart';
import 'package:onedistrict/core/utils/seo_tags.dart';
import 'package:onedistrict/core/utils/page_seo.dart';

class MyOrdersScreen extends StatefulWidget {
  const MyOrdersScreen({super.key});

  @override
  State<MyOrdersScreen> createState() => _MyOrdersScreenState();
}

class _MyOrdersScreenState extends State<MyOrdersScreen> {
  List<GroceryOrder> _orders = [];
  bool _loading = true;
  String _error = '';

  @override
  void initState() {
    super.initState();
    seo.set(
      title: PageSeo.myOrdersTitle,
      description: PageSeo.myOrdersDescription,
      keywords: PageSeo.myOrdersKeywords,
    );
    _load();
  }

  Future<void> _load() async {
    try {
      final orders = await GroceryService.fetchMyOrders();
      if (!mounted) return;
      setState(() {
        _orders = orders;
        _loading = false;
        _error = '';
      });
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
        title: Text(tr('od_my_orders')),
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: ResponsiveContent(
          maxWidth: 1200,
          child: _loading
          ? const OneDistrictBagLoaderScreen()
          : _error.isNotEmpty && _orders.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.cloud_off, size: 48, color: Colors.grey),
                      const SizedBox(height: 10),
                      Text(_error, style: const TextStyle(color: Colors.grey)),
                      const SizedBox(height: 12),
                      FilledButton.icon(onPressed: _load, icon: const Icon(Icons.refresh), label: Text(tr('retry'))),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: _orders.isEmpty
                      ? ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          children: [
                            const SizedBox(height: 120),
                            const Icon(Icons.receipt_long, size: 64, color: Colors.grey),
                            const SizedBox(height: 12),
                            Center(
                              child: Text(
                                tr('od_no_orders'),
                                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Center(child: Text(tr('od_no_orders_note'), style: const TextStyle(color: Colors.grey))),
                          ],
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.all(16),
                          itemCount: _orders.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 10),
                          itemBuilder: (context, i) => _OrderCard(
                            order: _orders[i],
                            onTap: () async {
                              await odPush(
                                context,
                                OrderTrackingScreen(orderId: _orders[i].id),
                                location: OdRoutes.orderDetail(_orders[i].id),
                              );
                              _load();
                            },
                          ),
                        ),
                ),
        ),
    );
  }
}

class _OrderCard extends StatelessWidget {
  final GroceryOrder order;
  final VoidCallback onTap;
  const _OrderCard({required this.order, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final tr = Provider.of<LanguageProvider>(context).tr;
    final status = order.status;
    final base = status == OrderStatus.waiting || status == OrderStatus.awaitingPayment
        ? const Color(0xFFF59E0B)
        : status == OrderStatus.failed || status == OrderStatus.cancelled || status == OrderStatus.rejected
            ? const Color(0xFFEF4444)
            : const Color(0xFF16A34A);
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
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    order.orderNo.isNotEmpty ? order.orderNo : 'Order #${order.id}',
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(color: base.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(8)),
                  child: Text(
                    tr('od_status_${OrderStatus.labelKey(status)}'),
                    style: TextStyle(color: base, fontSize: 11, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text('${order.items.length} ${order.items.length == 1 ? 'item' : 'items'} \u00b7 ${order.storeName}',
                style: TextStyle(fontSize: 13, color: Colors.grey[600])),
            const SizedBox(height: 4),
            Text(
              _fmtDate(order.createdAt),
              style: const TextStyle(fontSize: 12, color: Colors.grey),
            ),
            const Divider(height: 18),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  order.paymentMethod == 'cod' ? 'COD' : order.paymentMethod.toUpperCase(),
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.grey),
                ),
                Text(
                  '\u20B9${order.total.toStringAsFixed(0)}',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF2563EB)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _fmtDate(DateTime d) {
    final local = d.toLocal();
    final dd = local.day.toString().padLeft(2, '0');
    final mm = local.month.toString().padLeft(2, '0');
    final hh = local.hour.toString().padLeft(2, '0');
    final min = local.minute.toString().padLeft(2, '0');
    return '$dd-$mm-${local.year}, $hh:$min';
  }
}