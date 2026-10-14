import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:onedistrict/l10n/language_provider.dart';
import 'package:onedistrict/core/utils/error_message.dart';
import 'package:onedistrict/core/widgets/one_district_shimmer_skeleton.dart';
import 'package:onedistrict/features/promotions/models/promo_models.dart';
import 'package:onedistrict/features/promotions/services/promo_service.dart';
import 'package:onedistrict/features/admin/screens/admin_coupon_form_screen.dart';

/// Coupon & offer management: list, create, edit, change status, delete.
/// One tap punches straight into the full [AdminCouponFormScreen] editor.
class AdminCouponsScreen extends StatefulWidget {
  const AdminCouponsScreen({super.key});

  @override
  State<AdminCouponsScreen> createState() => _AdminCouponsScreenState();
}

class _AdminCouponsScreenState extends State<AdminCouponsScreen> {
  List<PromoCoupon> _coupons = [];
  bool _loading = true;
  String _error = '';
  int _busyId = 0;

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
      final coupons = await PromoService.fetchCoupons();
      if (!mounted) return;
      setState(() {
        _coupons = coupons;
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

  Future<void> _openForm([PromoCoupon? coupon]) async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => AdminCouponFormScreen(coupon: coupon),
      ),
    );
    if (saved == true) _load();
  }

  Future<void> _setStatus(PromoCoupon c, String status) async {
    setState(() => _busyId = c.id);
    try {
      await PromoService.setCouponStatus(c.id, status);
      await PromoService.saveCoupon(c.copyWith(status: status));
      if (!mounted) return;
      _toast('Coupon is now $status');
      _load();
    } catch (e) {
      if (!mounted) return;
      _toast(userErrorMessage(e));
    } finally {
      if (mounted) setState(() => _busyId = 0);
    }
  }

  Future<void> _delete(PromoCoupon c) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete ${c.code}?'),
        content: Text(
          'This removes the coupon and all of its links. '
          'Redemption history is kept.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await PromoService.deleteCoupon(c.id);
      if (!mounted) return;
      _toast('Coupon deleted');
      _load();
    } catch (e) {
      if (!mounted) return;
      _toast(userErrorMessage(e));
    }
  }

  void _toast(String msg) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(duration: const Duration(seconds: 3), content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final tr = Provider.of<LanguageProvider>(context).tr;
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Text(tr('promo_coupons')),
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
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openForm(),
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: Text(tr('promo_new_coupon')),
      ),
      body: _loading
          ? OneDistrictShimmerSkeleton.list()
          : _error.isNotEmpty
              ? _errorView(tr)
              : _coupons.isEmpty
                  ? _emptyView(tr)
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: ListView.separated(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                        itemCount: _coupons.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, i) => _CouponCard(
                          coupon: _coupons[i],
                          busy: _busyId == _coupons[i].id,
                          onEdit: () => _openForm(_coupons[i]),
                          onSetStatus: (s) => _setStatus(_coupons[i], s),
                          onDelete: () => _delete(_coupons[i]),
                        ),
                      ),
                    ),
    );
  }

  Widget _errorView(String Function(String) tr) => Center(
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
      );

  Widget _emptyView(String Function(String) tr) => Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.local_offer_outlined, size: 56, color: Colors.grey),
            const SizedBox(height: 12),
            Text(
              tr('promo_empty'),
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            Text(tr('promo_empty_sub'), style: const TextStyle(color: Colors.grey)),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: () => _openForm(),
              icon: const Icon(Icons.add),
              label: Text(tr('promo_new_coupon')),
            ),
          ],
        ),
      );
}

class _CouponCard extends StatelessWidget {
  final PromoCoupon coupon;
  final bool busy;
  final VoidCallback onEdit;
  final ValueChanged<String> onSetStatus;
  final VoidCallback onDelete;

  const _CouponCard({
    required this.coupon,
    required this.busy,
    required this.onEdit,
    required this.onSetStatus,
    required this.onDelete,
  });

  Color get _statusColor => switch (coupon.displayStatus) {
        'active' => const Color(0xFF16A34A),
        'scheduled' => const Color(0xFF0891B2),
        'paused' => const Color(0xFFD97706),
        'expired' => const Color(0xFF64748B),
        'archived' => const Color(0xFF64748B),
        _ => const Color(0xFF64748B),
      };

  IconData get _statusIcon => switch (coupon.displayStatus) {
        'active' => Icons.check_circle,
        'scheduled' => Icons.schedule,
        'paused' => Icons.pause_circle_outline,
        'expired' => Icons.history,
        'archived' => Icons.archive_outlined,
        _ => Icons.edit_note,
      };

  @override
  Widget build(BuildContext context) {
    final tr = Provider.of<LanguageProvider>(context).tr;
    final badge = coupon.isActiveNow ? 'ACTIVE NOW' : coupon.displayStatus.toUpperCase();
    final banner = '${coupon.code} - ${coupon.name}';
    final desc = _summary();
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      color: Theme.of(context).colorScheme.surface,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: _statusColor.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(_statusIcon, size: 14, color: _statusColor),
                      const SizedBox(width: 4),
                      Text(
                        badge,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: _statusColor,
                        ),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                if (busy)
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                else
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      PopupMenuButton<String>(
                        tooltip: 'Change status',
                        icon: const Icon(Icons.tune, size: 20),
                        onSelected: (v) {
                          if (v == 'delete') {
                            onDelete();
                          } else if (v != coupon.displayStatus) {
                            onSetStatus(v);
                          }
                        },
                        itemBuilder: (_) => [
                          for (final s in const [
                            'active',
                            'scheduled',
                            'paused',
                            'archived'
                          ])
                            if (s != coupon.displayStatus)
                              PopupMenuItem(
                                value: s,
                                child: Text('Set $s'),
                              ),
                          const PopupMenuDivider(),
                          const PopupMenuItem(
                            value: 'delete',
                            child: Text('Delete', style: TextStyle(color: Colors.red)),
                          ),
                        ],
                      ),
                      IconButton(
                        tooltip: 'Edit',
                        onPressed: onEdit,
                        icon: const Icon(Icons.edit_outlined, size: 20),
                      ),
                    ],
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xFF2563EB).withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    coupon.code,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF2563EB),
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    banner,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            if (desc.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(desc, style: TextStyle(fontSize: 12.5, color: Colors.grey[700])),
            ],
            const SizedBox(height: 10),
            Row(
              children: [
                _criterion(tr('coupon_type'), coupon.couponType),
                const SizedBox(width: 14),
                _criterion(tr('coupon_window'), _windowText),
                if (coupon.scope == 'store') ...[
                  const SizedBox(width: 14),
                  _criterion('Scope', 'Store'),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _criterion(String label, String value) => Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(fontSize: 11, color: Colors.grey),
            ),
            const SizedBox(height: 2),
            Text(
              value,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      );

  String get _windowText {
    final s = coupon.startsAt;
    final e = coupon.endsAt;
    if (s == null && e == null) return 'No end date';
    if (e == null) return '${s != null ? "${_fmt(s)} " : ""}onwards';
    return 'Until ${_fmt(e)}';
  }

  String _fmt(DateTime d) {
    final h = d.hour.toString().padLeft(2, '0');
    final m = d.minute.toString().padLeft(2, '0');
    return '${d.day}/${d.month} $h:$m';
  }

  String _summary() {
    final t = coupon.couponType;
    if (t == 'percent' || t == 'flash' || t == 'product_percent' ||
        t == 'category_percent' || t == 'brand_percent') {
      return '${coupon.value.toStringAsFixed(0)}% off';
    }
    if (t == 'fixed' || t == 'first_order' || t == 'product_fixed') {
      return '\u20B9${coupon.value.toStringAsFixed(0)} off';
    }
    if (t == 'free_delivery') return 'Free delivery';
    if (t == 'delivery_fixed') return '\u20B9${coupon.value.toStringAsFixed(0)} off delivery';
    if (t == 'delivery_percent') return '${coupon.value.toStringAsFixed(0)}% off delivery';
    if (t == 'bxgy_free') return 'Buy ${coupon.bxgyBuyQty} get ${coupon.bxgyGetQty} free';
    if (t == 'tiered') return 'Tiered discount';
    return t;
  }
}