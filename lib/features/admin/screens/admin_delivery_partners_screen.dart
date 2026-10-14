import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:onedistrict/core/widgets/one_district_shimmer_skeleton.dart';
import 'package:onedistrict/l10n/language_provider.dart';

/// Admin console section that lets an admin approve, suspend and re-activate
/// delivery partners registered from the separate delivery-partner app.
///
/// Reads through the admin-only `admin_list_delivery_partners` RPC and mutates
/// through `admin_set_partner_verification` (migration 049). Both are guarded
/// server-side by `public.event_is_admin()`, so this screen is safe to mount on
/// any surface — the database rejects non-admin callers.
class AdminDeliveryPartnersScreen extends StatefulWidget {
  const AdminDeliveryPartnersScreen({super.key});

  @override
  State<AdminDeliveryPartnersScreen> createState() =>
      _AdminDeliveryPartnersScreenState();
}

enum _PartnerFilter { all, pending, verified, suspended }

class _AdminDeliveryPartnersScreenState
    extends State<AdminDeliveryPartnersScreen> {
  List<Map<String, dynamic>> _partners = [];
  final Set<int> _busy = {};
  bool _loading = true;
  _PartnerFilter _filter = _PartnerFilter.all;
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) setState(() => _loading = true);
    try {
      final data = await Supabase.instance.client
          .rpc('admin_list_delivery_partners', params: {'p_filter': 'all'});
      final list = (data as List)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
      if (mounted) {
        setState(() {
          _partners = list;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _setVerification(
    Map<String, dynamic> partner, {
    required bool verified,
    required bool active,
    required String successMessage,
  }) async {
    final tr = Provider.of<LanguageProvider>(context, listen: false).tr;
    final id = _asInt(partner['id']);
    if (id == null) return;
    setState(() => _busy.add(id));
    try {
      await Supabase.instance.client.rpc(
        'admin_set_partner_verification',
        params: {
          'p_partner_id': id,
          'p_verified': verified,
          'p_active': active,
        },
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 3),
          content: Text(successMessage),
        ),
      );
      await _load(silent: true);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 3),
            content: Text(tr('error_generic')),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy.remove(id));
    }
  }

  Future<void> _unverify(Map<String, dynamic> partner) async {
    final tr = Provider.of<LanguageProvider>(context, listen: false).tr;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Un-verify partner'),
        content: Text(
          'Remove verification for ${_nameOf(partner)}? '
          'They will be unable to go online or accept orders.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(tr('cancel')),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Un-verify'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _setVerification(
      partner,
      verified: false,
      active: false,
      successMessage: 'Partner un-verified',
    );
  }

  String _nameOf(Map<String, dynamic> p) {
    final name = (p['full_name'] ?? '').toString().trim();
    return name.isEmpty ? 'Unnamed partner' : name;
  }

  static int? _asInt(Object? v) {
    if (v is int) return v;
    if (v is num) return v.toInt();
    return int.tryParse('$v');
  }

  static double _asDouble(Object? v) {
    if (v is num) return v.toDouble();
    return double.tryParse('$v') ?? 0;
  }

  static bool _asBool(Object? v) => v == true || '$v' == 'true';

  List<Map<String, dynamic>> get _visible {
    final q = _query.trim().toLowerCase();
    return _partners.where((p) {
      final verified = _asBool(p['is_verified']);
      final active = _asBool(p['is_active']);
      switch (_filter) {
        case _PartnerFilter.pending:
          if (verified) return false;
        case _PartnerFilter.verified:
          if (!verified) return false;
        case _PartnerFilter.suspended:
          if (active) return false;
        case _PartnerFilter.all:
          break;
      }
      if (q.isEmpty) return true;
      final name = (p['full_name'] ?? '').toString().toLowerCase();
      final phone = (p['phone'] ?? '').toString().toLowerCase();
      return name.contains(q) || phone.contains(q);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final tr = Provider.of<LanguageProvider>(context).tr;
    final visible = _visible;
    final total = _partners.length;
    final pending =
        _partners.where((p) => !_asBool(p['is_verified'])).length;
    final verified =
        _partners.where((p) => _asBool(p['is_verified'])).length;
    final active = _partners.where((p) => _asBool(p['is_active'])).length;

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: const Text('Delivery Partners'),
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _loading ? null : () => _load(),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: _loading
          ? OneDistrictShimmerSkeleton.list()
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildToolbar(tr),
                _buildSummary(total, pending, verified, active),
                const Divider(height: 1),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: () => _load(),
                    child: visible.isEmpty
                        ? ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            children: [
                              const SizedBox(height: 120),
                              const Icon(Icons.delivery_dining_outlined,
                                  size: 60, color: Colors.grey),
                              const SizedBox(height: 12),
                              const Center(
                                child: Text(
                                  'No delivery partners yet',
                                  style: TextStyle(
                                      fontSize: 16, color: Colors.grey),
                                ),
                              ),
                            ],
                          )
                        : ListView.builder(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.all(16),
                            itemCount: visible.length,
                            itemBuilder: (context, index) =>
                                _buildPartnerCard(visible[index]),
                          ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildToolbar(String Function(String) tr) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Wrap(
        spacing: 12,
        runSpacing: 12,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          SizedBox(
            width: 280,
            child: TextField(
              controller: _searchCtrl,
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                isDense: true,
                hintText: 'Search name or phone',
                prefixIcon: const Icon(Icons.search, size: 20),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.clear, size: 18),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() => _query = '');
                        },
                      ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
          _filterChip('All', _PartnerFilter.all),
          _filterChip('Pending', _PartnerFilter.pending),
          _filterChip('Verified', _PartnerFilter.verified),
          _filterChip('Suspended', _PartnerFilter.suspended),
        ],
      ),
    );
  }

  Widget _filterChip(String label, _PartnerFilter value) {
    final selected = _filter == value;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => setState(() => _filter = value),
      selectedColor: const Color(0xFF2563EB),
      labelStyle: TextStyle(
        color: selected ? Colors.white : const Color(0xFF334155),
        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
      ),
    );
  }

  Widget _buildSummary(int total, int pending, int verified, int active) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          _statCard('Total', total, const Color(0xFF334155)),
          _statCard('Pending', pending, const Color(0xFFF59E0B)),
          _statCard('Verified', verified, const Color(0xFF16A34A)),
          _statCard('Active', active, const Color(0xFF2563EB)),
        ],
      ),
    );
  }

  Widget _statCard(String label, int value, Color color) {
    return Container(
      width: 150,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 12, color: Colors.grey),
          ),
          const SizedBox(height: 4),
          Text(
            '$value',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPartnerCard(Map<String, dynamic> p) {
    final id = _asInt(p['id']);
    final verified = _asBool(p['is_verified']);
    final active = _asBool(p['is_active']);
    final busy = id != null && _busy.contains(id);

    return Card(
      elevation: 2,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              _nameOf(p),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          _statusChip(verified, active),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 16,
                        runSpacing: 4,
                        children: [
                          _meta(Icons.phone_outlined,
                              (p['phone'] ?? '').toString().isEmpty
                                  ? '-'
                                  : p['phone'].toString()),
                          _meta(Icons.two_wheeler_outlined,
                              _vehicleLabel(p['vehicle_type'])),
                          _meta(Icons.star_outline,
                              _asDouble(p['rating']).toStringAsFixed(1)),
                          _meta(Icons.place_outlined,
                              _availabilityLabel(p['availability'])),
                          _meta(Icons.calendar_today_outlined,
                              _formatDate(p['created_at'])),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (busy)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 6),
                child: SizedBox(
                  height: 20,
                  width: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              )
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (!verified)
                    _actionButton(
                      label: 'Verify',
                      icon: Icons.check_circle_outline,
                      color: const Color(0xFF16A34A),
                      onPressed: () => _setVerification(
                        p,
                        verified: true,
                        active: true,
                        successMessage: 'Partner verified',
                      ),
                    ),
                  if (verified && active)
                    _actionButton(
                      label: 'Suspend',
                      icon: Icons.pause_circle_outline,
                      color: const Color(0xFFF59E0B),
                      onPressed: () => _setVerification(
                        p,
                        verified: true,
                        active: false,
                        successMessage: 'Partner suspended',
                      ),
                    ),
                  if (!active)
                    _actionButton(
                      label: 'Reactivate',
                      icon: Icons.play_circle_outline,
                      color: const Color(0xFF2563EB),
                      onPressed: () => _setVerification(
                        p,
                        verified: verified,
                        active: true,
                        successMessage: 'Partner reactivated',
                      ),
                    ),
                  if (verified)
                    _actionButton(
                      label: 'Un-verify',
                      icon: Icons.cancel_outlined,
                      color: Colors.red,
                      onPressed: () => _unverify(p),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _statusChip(bool verified, bool active) {
    late Color bg;
    late Color fg;
    late String label;
    if (!active) {
      bg = const Color(0xFFFEF3C7);
      fg = const Color(0xFFB45309);
      label = 'Suspended';
    } else if (verified) {
      bg = const Color(0xFFDCFCE7);
      fg = const Color(0xFF15803D);
      label = 'Verified';
    } else {
      bg = const Color(0xFFFEE2E2);
      fg = const Color(0xFFB91C1C);
      label = 'Pending';
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: fg,
        ),
      ),
    );
  }

  Widget _meta(IconData icon, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: Colors.grey),
        const SizedBox(width: 4),
        Text(
          text,
          style: const TextStyle(fontSize: 12.5, color: Color(0xFF475569)),
        ),
      ],
    );
  }

  Widget _actionButton({
    required String label,
    required IconData icon,
    required Color color,
    required VoidCallback onPressed,
  }) {
    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 18),
      label: Text(label),
      style: OutlinedButton.styleFrom(
        foregroundColor: color,
        side: BorderSide(color: color.withValues(alpha: 0.5)),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
      ),
    );
  }

  static String _vehicleLabel(Object? v) {
    switch ('$v') {
      case 'bike':
        return 'Bike';
      case 'scooter':
        return 'Scooter';
      case 'cycle':
        return 'Cycle';
      case 'other':
        return 'Other';
      default:
        return v?.toString() ?? '-';
    }
  }

  static String _availabilityLabel(Object? v) {
    switch ('$v') {
      case 'online':
        return 'Online';
      case 'offline':
        return 'Offline';
      case 'busy':
        return 'Busy';
      default:
        return '-';
    }
  }

  static String _formatDate(Object? v) {
    if (v == null) return '-';
    final dt = DateTime.tryParse('$v');
    if (dt == null) return '-';
    return DateFormat('d MMM yyyy').format(dt.toLocal());
  }
}
