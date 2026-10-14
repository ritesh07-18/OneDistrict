import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:onedistrict/l10n/language_provider.dart';
import 'package:onedistrict/core/utils/error_message.dart';
import 'package:onedistrict/features/grocery/services/grocery_service.dart';

/// Admin-only profit overview: what was sold, what it cost, and the margin.
/// Purchase cost never leaves the admin surface — customers only ever see the
/// inclusive GST price.
class AdminMarginReportScreen extends StatefulWidget {
  const AdminMarginReportScreen({super.key});

  @override
  State<AdminMarginReportScreen> createState() => _AdminMarginReportScreenState();
}

class _AdminMarginReportScreenState extends State<AdminMarginReportScreen> {
  int _days = 30;
  bool _loading = true;
  String _error = '';
  Map<String, dynamic> _data = const {};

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
      final to = DateTime.now();
      final from = to.subtract(Duration(days: _days));
      final res = await GroceryService.fetchMarginReport(from: from, to: to);
      if (!mounted) return;
      setState(() {
        _data = res;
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

  num _n(String k) => (_data[k] as num?) ?? 0;

  String _money(num v) => '\u20B9${v.toStringAsFixed(2)}';

  @override
  Widget build(BuildContext context) {
    final tr = Provider.of<LanguageProvider>(context).tr;
    final revenue = _n('revenue');
    final margin = _n('gross_margin');
    final marginPct = revenue > 0 ? (margin / revenue * 100) : 0;
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Text(tr('od_margin_report')),
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              children: [
                for (final d in const [7, 30, 90])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text('${d}d'),
                      selected: _days == d,
                      onSelected: (_) {
                        setState(() => _days = d);
                        _load();
                      },
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            if (_loading)
              const Padding(
                padding: EdgeInsets.only(top: 60),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_error.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 60),
                child: Center(
                  child: Column(
                    children: [
                      const Icon(Icons.error_outline, size: 44, color: Colors.grey),
                      const SizedBox(height: 10),
                      Text(_error, style: const TextStyle(color: Colors.grey)),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: _load,
                        icon: const Icon(Icons.refresh),
                        label: Text(tr('retry')),
                      ),
                    ],
                  ),
                ),
              )
            else ...[
              _MetricCard(
                title: tr('od_revenue'),
                value: _money(revenue),
                icon: Icons.currency_rupee,
                color: const Color(0xFF2563EB),
                subtitle: '${_n('orders').toInt()} ${tr('od_orders')}',
              ),
              const SizedBox(height: 12),
              _MetricCard(
                title: tr('od_purchase_cost'),
                value: _money(_n('cost')),
                icon: Icons.inventory_2_outlined,
                color: const Color(0xFF6B7280),
                subtitle: tr('od_purchase_cost_sub'),
              ),
              const SizedBox(height: 12),
              _MetricCard(
                title: tr('od_gross_margin'),
                value: _money(margin),
                icon: Icons.trending_up,
                color: margin >= 0 ? const Color(0xFF16A34A) : const Color(0xFFEF4444),
                subtitle: '${marginPct.toStringAsFixed(1)}% ${tr('od_of_revenue')}',
              ),
              const SizedBox(height: 12),
              _MetricCard(
                title: tr('od_gst_collected'),
                value: _money(_n('gst_collected')),
                icon: Icons.receipt_long_outlined,
                color: const Color(0xFF9333EA),
                subtitle: tr('od_gst_collected_sub'),
              ),
              const SizedBox(height: 12),
              _MetricCard(
                title: tr('od_discounts_given'),
                value: _money(_n('discounts')),
                icon: Icons.local_offer_outlined,
                color: const Color(0xFFF59E0B),
                subtitle: '${tr('od_delivery_collected')}: ${_money(_n('delivery_collected'))}',
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  final String title;
  final String value;
  final String subtitle;
  final IconData icon;
  final Color color;
  const _MetricCard({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(blurRadius: 6, color: Colors.black12, offset: Offset(0, 2)),
        ],
      ),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: color.withValues(alpha: 0.12),
            child: Icon(icon, color: color),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: TextStyle(fontSize: 13, color: Colors.grey[600])),
                const SizedBox(height: 2),
                Text(value,
                    style: TextStyle(
                        fontSize: 20, fontWeight: FontWeight.bold, color: color)),
                const SizedBox(height: 2),
                Text(subtitle,
                    style: TextStyle(fontSize: 11.5, color: Colors.grey[600])),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
