import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:onedistrict/l10n/language_provider.dart';
import 'package:onedistrict/core/utils/error_message.dart';
import 'package:onedistrict/core/widgets/one_district_shimmer_skeleton.dart';
import 'package:onedistrict/features/promotions/models/promo_models.dart';
import 'package:onedistrict/features/promotions/services/promo_service.dart';

/// Promotions overview: headline KPIs, expiring-soon and near-limit alerts,
/// and the most recent redemptions. All numbers come from the server's
/// `promo_dashboard_stats` aggregation so the UI never double-counts.
class AdminPromoDashboardScreen extends StatefulWidget {
  const AdminPromoDashboardScreen({super.key});

  @override
  State<AdminPromoDashboardScreen> createState() =>
      _AdminPromoDashboardScreenState();
}

class _AdminPromoDashboardScreenState extends State<AdminPromoDashboardScreen> {
  PromoDashboardStats? _stats;
  List<PromoRedemption> _redemptions = [];
  bool _loading = true;
  String _error = '';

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
      final results = await Future.wait([
        PromoService.dashboardStats(
            from: DateTime.now().subtract(const Duration(days: 30))),
        PromoService.fetchRedemptions(limit: 10),
      ]);
      if (!mounted) return;
      setState(() {
        _stats = results[0] as PromoDashboardStats;
        _redemptions = results[1] as List<PromoRedemption>;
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

  @override
  Widget build(BuildContext context) {
    final tr = Provider.of<LanguageProvider>(context).tr;
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Text(tr('promo_dashboard')),
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _loading ? null : _load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: _loading
          ? OneDistrictShimmerSkeleton.list()
          : _error.isNotEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.cloud_off, size: 44, color: Colors.grey),
                      const SizedBox(height: 10),
                      Text(_error, textAlign: TextAlign.center),
                      const SizedBox(height: 8),
                      TextButton.icon(
                        onPressed: _load,
                        icon: const Icon(Icons.refresh),
                        label: Text(tr('retry')),
                      ),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      _statsGrid(),
                      if (_stats!.expiringSoon.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        _alertCard(
                          title: 'Expiring in 7 days',
                          icon: Icons.hourglass_bottom,
                          color: const Color(0xFFD97706),
                          rows: [
                            for (final c in _stats!.expiringSoon)
                              '${c["code"]} — until '
                              '${_fmt(DateTime.tryParse((c["ends_at"] ?? "").toString()))}',
                          ],
                        ),
                      ],
                      if (_stats!.nearLimits.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        _alertCard(
                          title: 'Near usage limit',
                          icon: Icons.local_fire_department,
                          color: const Color(0xFFDC2626),
                          rows: [
                            for (final c in _stats!.nearLimits)
                              '${c["code"]} — ${c["used"]}/${c["max_total_redemptions"]} used',
                          ],
                        ),
                      ],
                      const SizedBox(height: 20),
                      Text(
                        'Recent redemptions',
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 10),
                      if (_redemptions.isEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 16),
                          child: Text('No redemptions yet.',
                              style: TextStyle(color: Colors.grey)),
                        )
                      else
                        ..._redemptions.map(_recentRedemptionTile),
                    ],
                  ),
                ),
    );
  }

  String _fmt(DateTime? d) {
    if (d == null) return 'soon';
    final local = d.toLocal();
    return '${local.day}/${local.month}';
  }

  Widget _statsGrid() {
    final s = _stats!;
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        _statCard('Coupons', '${s.couponsTotal}', const Color(0xFF2563EB)),
        _statCard('Active', '${s.couponsActive}', const Color(0xFF16A34A)),
        _statCard('Scheduled', '${s.couponsScheduled}', const Color(0xFF0891B2)),
        _statCard('Expired', '${s.couponsExpired}', const Color(0xFF64748B)),
        _statCard('Redemptions (30d)', '${s.redemptionsInWindow}',
            const Color(0xFF7C3AED)),
        _statCard('Discounted (30d)', '₹${s.discountTotal.toStringAsFixed(0)}',
            const Color(0xFFD97706)),
        _statCard('Orders with promo', '${s.ordersWithPromo}',
            const Color(0xFF0D9488)),
        _statCard('Reverse', '${s.reversedTotal}', const Color(0xFFDC2626)),
      ],
    );
  }

  Widget _statCard(String label, String value, Color color) {
    return Container(
      width: 150,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(14),
        boxShadow: const [
          BoxShadow(blurRadius: 6, color: Colors.black12, offset: Offset(0, 2)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              value,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(label,
              style: const TextStyle(fontSize: 12, color: Colors.grey)),
        ],
      ),
    );
  }

  Widget _alertCard({
    required String title,
    required IconData icon,
    required Color color,
    required List<String> rows,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: color),
              const SizedBox(width: 8),
              Text(title,
                  style: TextStyle(
                      fontSize: 14, fontWeight: FontWeight.bold, color: color)),
            ],
          ),
          const SizedBox(height: 8),
          for (final r in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Text(r, style: const TextStyle(fontSize: 12.5)),
            ),
        ],
      ),
    );
  }

  Widget _recentRedemptionTile(PromoRedemption r) {
    final color = switch (r.status) {
      'applied' => const Color(0xFF16A34A),
      'reserved' => const Color(0xFF0891B2),
      'reversed' => const Color(0xFFDC2626),
      'expired' => const Color(0xFF64748B),
      _ => const Color(0xFF64748B),
    };
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(Icons.local_offer_outlined, size: 18, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${r.code}  ·  ${r.couponName.isEmpty ? "—" : r.couponName}',
                  style:
                      const TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 2),
                Text(
                  'Order #${r.orderId ?? "-"}  ·  '
                  '${r.createdAt.day}/${r.createdAt.month} '
                  '${r.createdAt.hour}:${r.createdAt.minute.toString().padLeft(2, "0")}',
                  style: const TextStyle(fontSize: 11.5, color: Colors.grey),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text('− ₹${r.totalDiscount.toStringAsFixed(0)}',
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: color)),
              const SizedBox(height: 2),
              Text(r.status, style: TextStyle(fontSize: 10.5, color: color)),
            ],
          ),
        ],
      ),
    );
  }
}