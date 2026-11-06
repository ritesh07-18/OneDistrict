import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:onedistrict/core/widgets/one_district_shimmer_skeleton.dart';
import 'package:onedistrict/l10n/language_provider.dart';

/// Admin Verification Console for OneDistrict Service Partner Applications.
///
/// Integrated directly into the OneDistrict Admin Dashboard. Lists applications
/// via `admin_list_service_partner_applications` RPC and executes reviews via
/// `admin_review_service_partner_application`.
class AdminServicePartnersScreen extends StatefulWidget {
  const AdminServicePartnersScreen({super.key});

  @override
  State<AdminServicePartnersScreen> createState() =>
      _AdminServicePartnersScreenState();
}

enum _AppFilter { all, pending, approved, rejected, changesRequested }

class _AdminServicePartnersScreenState
    extends State<AdminServicePartnersScreen> {
  List<Map<String, dynamic>> _applications = [];
  final Set<int> _busy = {};
  bool _loading = true;
  _AppFilter _filter = _AppFilter.all;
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
      final filterStr = switch (_filter) {
        _AppFilter.pending => 'pending_review',
        _AppFilter.approved => 'approved',
        _AppFilter.rejected => 'rejected',
        _AppFilter.changesRequested => 'changes_requested',
        _AppFilter.all => 'all',
      };

      final data = await Supabase.instance.client
          .rpc('admin_list_service_partner_applications', params: {'p_filter': filterStr});

      final list = (data as List)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();

      if (mounted) {
        setState(() {
          _applications = list;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _reviewApplication(
    int appId, {
    required String action, // 'approve', 'reject', 'request_changes', 'save_for_later'
    required String notes,
  }) async {
    final tr = Provider.of<LanguageProvider>(context, listen: false).tr;
    setState(() => _busy.add(appId));
    try {
      await Supabase.instance.client.rpc(
        'admin_review_service_partner_application',
        params: {
          'p_application_id': appId,
          'p_action': action,
          'p_notes': notes,
        },
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 3),
          content: Text('Application review updated successfully.'),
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
      if (mounted) setState(() => _busy.remove(appId));
    }
  }

  void _showDetailModal(Map<String, dynamic> app) {
    final appId = _asInt(app['id']);
    final appNo = app['application_no']?.toString() ?? '#APP-$appId';
    final name = app['full_name']?.toString() ?? 'Service Partner';
    final phone = app['phone']?.toString() ?? '-';
    final category = app['category']?.toString() ?? 'Electrician';
    final status = app['verification_status']?.toString() ?? 'pending_review';
    final address = app['address']?.toString() ?? '-';
    final district = app['district']?.toString() ?? '-';
    final city = app['city']?.toString() ?? '-';

    List<String> skills = [];
    if (app['skills'] is List) {
      skills = (app['skills'] as List).map((e) => e.toString()).toList();
    }

    final notesController = TextEditingController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.85,
        maxChildSize: 0.95,
        minChildSize: 0.5,
        expand: false,
        builder: (_, scrollCtrl) => ListView(
          controller: scrollCtrl,
          padding: const EdgeInsets.all(24),
          children: [
            Center(
              child: Container(
                width: 50,
                height: 5,
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                CircleAvatar(
                  radius: 28,
                  backgroundColor: const Color(0xFF2563EB),
                  child: Text(
                    name.isNotEmpty ? name[0].toUpperCase() : 'P',
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.bold),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name,
                          style: const TextStyle(
                              fontSize: 20, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 2),
                      Text('$appNo · $phone',
                          style: TextStyle(color: Colors.grey[700])),
                    ],
                  ),
                ),
                _statusBadge(status),
              ],
            ),
            const Divider(height: 32),
            _sectionTitle('Professional Details'),
            _kv('Primary Category', category.toUpperCase()),
            _kv('Specialties / Skills', skills.isEmpty ? 'General' : skills.join(', ')),
            _kv('Experience', '${app['experience_years'] ?? 1} Years'),
            const Divider(height: 28),
            _sectionTitle('Service Area & Address'),
            _kv('Address', address),
            _kv('District & City', '$district, $city'),
            const Divider(height: 28),
            _sectionTitle('Submitted Bank Details'),
            _kv('Account Number', _maskedAccount(app['bank_details'])),
            const Divider(height: 28),
            _sectionTitle('Admin Review Actions'),
            TextField(
              controller: notesController,
              decoration: const InputDecoration(
                labelText: 'Review Notes / Correction Feedback',
                hintText: 'Enter reason for rejection or change request...',
              ),
            ),
            const SizedBox(height: 20),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                ElevatedButton.icon(
                  onPressed: () {
                    Navigator.pop(ctx);
                    if (appId != null) {
                      _reviewApplication(appId,
                          action: 'approve', notes: notesController.text.trim());
                    }
                  },
                  icon: const Icon(Icons.check_circle),
                  label: const Text('Approve Partner'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF16A34A),
                    foregroundColor: Colors.white,
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: () {
                    Navigator.pop(ctx);
                    if (appId != null) {
                      _reviewApplication(appId,
                          action: 'request_changes',
                          notes: notesController.text.trim().isEmpty
                              ? 'Admin requested profile updates.'
                              : notesController.text.trim());
                    }
                  },
                  icon: const Icon(Icons.edit_note),
                  label: const Text('Request Changes'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF2563EB),
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: () {
                    Navigator.pop(ctx);
                    if (appId != null) {
                      _reviewApplication(appId,
                          action: 'reject',
                          notes: notesController.text.trim().isEmpty
                              ? 'Application rejected by admin.'
                              : notesController.text.trim());
                    }
                  },
                  icon: const Icon(Icons.cancel),
                  label: const Text('Reject Application'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFFDC2626),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(title,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
    );
  }

  Widget _kv(String k, String v) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 140,
            child: Text(k,
                style: TextStyle(color: Colors.grey[600], fontSize: 13)),
          ),
          Expanded(
            child: Text(v,
                style: const TextStyle(
                    fontWeight: FontWeight.w600, fontSize: 13.5)),
          ),
        ],
      ),
    );
  }

  String _maskedAccount(dynamic bank) {
    if (bank is Map && bank['account_number'] != null) {
      final acc = bank['account_number'].toString();
      if (acc.length >= 4) {
        return '••••${acc.substring(acc.length - 4)} (${bank['bank_name'] ?? 'Bank'})';
      }
      return acc;
    }
    return 'Not Provided';
  }

  static int? _asInt(Object? v) {
    if (v is int) return v;
    if (v is num) return v.toInt();
    return int.tryParse('$v');
  }

  List<Map<String, dynamic>> get _visible {
    final q = _query.trim().toLowerCase();
    return _applications.where((app) {
      if (q.isEmpty) return true;
      final name = (app['full_name'] ?? '').toString().toLowerCase();
      final phone = (app['phone'] ?? '').toString().toLowerCase();
      final appNo = (app['application_no'] ?? '').toString().toLowerCase();
      return name.contains(q) || phone.contains(q) || appNo.contains(q);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final visible = _visible;
    final total = _applications.length;

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: const Text('Partner Verification Applications'),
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
                _buildToolbar(),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  child: Text('Showing ${visible.length} of $total applications',
                      style: TextStyle(color: Colors.grey[700], fontSize: 12.5)),
                ),
                const Divider(height: 1),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: () => _load(),
                    child: visible.isEmpty
                        ? ListView(
                            children: const [
                              SizedBox(height: 120),
                              Icon(Icons.assignment_ind_outlined,
                                  size: 60, color: Colors.grey),
                              SizedBox(height: 12),
                              Center(
                                child: Text(
                                  'No partner verification applications found',
                                  style: TextStyle(
                                      fontSize: 16, color: Colors.grey),
                                ),
                              ),
                            ],
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.all(16),
                            itemCount: visible.length,
                            itemBuilder: (context, index) =>
                                _buildApplicationCard(visible[index]),
                          ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildToolbar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Wrap(
        spacing: 10,
        runSpacing: 10,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          SizedBox(
            width: 280,
            child: TextField(
              controller: _searchCtrl,
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                isDense: true,
                hintText: 'Search name, phone or App ID',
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
          _filterChip('All', _AppFilter.all),
          _filterChip('Pending Review', _AppFilter.pending),
          _filterChip('Approved', _AppFilter.approved),
          _filterChip('Changes Requested', _AppFilter.changesRequested),
          _filterChip('Rejected', _AppFilter.rejected),
        ],
      ),
    );
  }

  Widget _filterChip(String label, _AppFilter value) {
    final selected = _filter == value;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) {
        setState(() => _filter = value);
        _load();
      },
      selectedColor: const Color(0xFF2563EB),
      labelStyle: TextStyle(
        color: selected ? Colors.white : const Color(0xFF334155),
        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
      ),
    );
  }

  Widget _buildApplicationCard(Map<String, dynamic> app) {
    final appId = _asInt(app['id']);
    final appNo = app['application_no']?.toString() ?? '#APP-$appId';
    final name = (app['full_name'] ?? '').toString().trim();
    final phone = (app['phone'] ?? '').toString().trim();
    final category = (app['category'] ?? 'Electrician').toString();
    final status = (app['verification_status'] ?? 'pending_review').toString();
    final submittedAt = app['submitted_at'] != null
        ? DateFormat('d MMM yyyy, h:mm a').format(DateTime.parse(app['submitted_at'].toString()).toLocal())
        : '-';

    return Card(
      elevation: 2,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    name.isEmpty ? 'Unnamed Partner' : name,
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
                _statusBadge(status),
              ],
            ),
            const SizedBox(height: 6),
            Text('$appNo · $category · $phone',
                style: TextStyle(color: Colors.grey[700], fontSize: 13)),
            const SizedBox(height: 4),
            Text('Submitted: $submittedAt',
                style: TextStyle(color: Colors.grey[600], fontSize: 12)),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => _showDetailModal(app),
                icon: const Icon(Icons.assignment_ind, size: 18),
                label: const Text('Review Application Details'),
                style: OutlinedButton.styleFrom(
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _statusBadge(String status) {
    late Color bg;
    late Color fg;
    late String label;

    switch (status.toLowerCase()) {
      case 'approved':
        bg = const Color(0xFFDCFCE7);
        fg = const Color(0xFF15803D);
        label = 'Approved';
        break;
      case 'rejected':
        bg = const Color(0xFFFEE2E2);
        fg = const Color(0xFFB91C1C);
        label = 'Rejected';
        break;
      case 'changes_requested':
        bg = const Color(0xFFFEF3C7);
        fg = const Color(0xFFB45309);
        label = 'Changes Requested';
        break;
      default:
        bg = const Color(0xFFEFF6FF);
        fg = const Color(0xFF1D4ED8);
        label = 'Pending Review';
        break;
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
}
