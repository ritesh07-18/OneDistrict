import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:onedistrict/core/widgets/one_district_shimmer_skeleton.dart';
import 'package:onedistrict/l10n/language_provider.dart';

/// OneDistrict Centralized Operations Portal - Partner Registration & Verification System.
///
/// Provides a complete end-to-end partner approval interface connected to the canonical
/// `public.service_partners` & `public.partner_applications` tables.
class AdminServicePartnersScreen extends StatefulWidget {
  const AdminServicePartnersScreen({super.key});

  @override
  State<AdminServicePartnersScreen> createState() =>
      _AdminServicePartnersScreenState();
}

enum _TabFilter { pending, verified, rejected, all }

class _AdminServicePartnersScreenState
    extends State<AdminServicePartnersScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  RealtimeChannel? _realtimeChannel;

  List<Map<String, dynamic>> _allApplications = [];
  final Set<int> _busyIds = {};
  bool _loading = true;
  String? _errorMessage;

  // Search & Filters
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';
  String _selectedCategory = 'all';
  String _selectedDistrict = 'all';
  String _sortBy = 'newest'; // 'newest', 'oldest', 'name_asc'

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this, initialIndex: 0);
    _loadApplications();
    _subscribeRealtime();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchCtrl.dispose();
    _realtimeChannel?.unsubscribe();
    super.dispose();
  }

  /// Subscribe to Supabase Realtime updates on partner applications
  void _subscribeRealtime() {
    try {
      _realtimeChannel = Supabase.instance.client
          .channel('public:partner_applications_admin_sub')
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'partner_applications',
            callback: (payload) {
              if (mounted) {
                _loadApplications(silent: true);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Row(
                      children: [
                        Icon(Icons.notifications_active, color: Colors.white, size: 18),
                        SizedBox(width: 10),
                        Text('Realtime Update: Partner application list updated!'),
                      ],
                    ),
                    backgroundColor: Color(0xFF2563EB),
                    duration: Duration(seconds: 3),
                  ),
                );
              }
            },
          )
          .subscribe();
    } catch (_) {
      // Realtime graceful fallback
    }
  }

  Future<void> _loadApplications({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _loading = true;
        _errorMessage = null;
      });
    }

    try {
      List<Map<String, dynamic>> list = [];
      try {
        final data = await Supabase.instance.client
            .rpc('admin_list_service_partner_applications', params: {'p_filter': 'all'});
        if (data is List) {
          list = data.map((e) => Map<String, dynamic>.from(e as Map)).toList();
        }
      } catch (_) {
        // RPC fallback to direct table queries
      }

      // Fallback direct multi-table query if RPC returns empty or fails
      if (list.isEmpty) {
        final Map<String, Map<String, dynamic>> partnerMap = {};

        // 1. Query service_partners
        try {
          final spData = await Supabase.instance.client
              .from('service_partners')
              .select()
              .order('created_at', ascending: false);
          for (var item in (spData as List)) {
            final m = Map<String, dynamic>.from(item as Map);
            final key = 'sp_${m['id']}';
            partnerMap[key] = {
              'id': m['id'],
              'application_no': m['application_no'] ?? '#APP-${m['id']}',
              'partner_id': m['id'],
              'user_id': m['user_id'],
              'full_name': m['full_name'] ?? 'Service Partner',
              'phone': m['phone'] ?? '-',
              'email': m['email'] ?? '',
              'profile_photo_url': m['profile_photo_url'] ?? '',
              'category': m['category'] ?? 'electrician',
              'additional_categories': m['additional_categories'] ?? [],
              'skills': m['skills'] ?? [],
              'experience_years': m['experience_years'] ?? 1,
              'address': m['address'] ?? '',
              'district': m['district'] ?? '',
              'city': m['city'] ?? '',
              'bank_details': m['bank_details'] ?? {},
              'service_area': m['service_area'] ?? {},
              'submitted_profile': m,
              'verification_status': m['verification_status'] ?? 'pending_review',
              'is_verified': m['is_verified'] == true,
              'is_active': m['is_active'] != false,
              'rejection_reason': m['rejection_reason'] ?? '',
              'submitted_at': m['submitted_at'] ?? m['created_at'],
              'reviewed_at': m['reviewed_at'],
            };
          }
        } catch (_) {}

        // 2. Query partner_applications
        try {
          final paData = await Supabase.instance.client
              .from('partner_applications')
              .select()
              .order('submitted_at', ascending: false);
          for (var item in (paData as List)) {
            final m = Map<String, dynamic>.from(item as Map);
            final pId = m['partner_id']?.toString();
            final key = 'sp_$pId';
            if (pId != null && partnerMap.containsKey(key)) {
              partnerMap[key]!['application_no'] = m['application_no'] ?? partnerMap[key]!['application_no'];
              partnerMap[key]!['submitted_profile'] = m['submitted_profile'] ?? partnerMap[key]!['submitted_profile'];
              partnerMap[key]!['submitted_at'] = m['submitted_at'] ?? partnerMap[key]!['submitted_at'];
            }
          }
        } catch (_) {}

        // 3. Query service_professionals (legacy/fallback)
        try {
          final sprData = await Supabase.instance.client
              .from('service_professionals')
              .select()
              .order('created_at', ascending: false);
          for (var item in (sprData as List)) {
            final m = Map<String, dynamic>.from(item as Map);
            final idStr = 'pro_${m['id']}';
            if (!partnerMap.containsKey(idStr)) {
              partnerMap[idStr] = {
                'id': m['id'],
                'application_no': '#PRO-${m['id'].toString().substring(0, m['id'].toString().length > 6 ? 6 : m['id'].toString().length)}',
                'partner_id': m['id'],
                'user_id': m['id'],
                'full_name': m['name'] ?? m['full_name'] ?? 'Service Professional',
                'phone': m['phone'] ?? '-',
                'email': m['email'] ?? '',
                'profile_photo_url': m['avatar_url'] ?? '',
                'category': 'service_professional',
                'additional_categories': [],
                'skills': m['skills'] ?? [],
                'experience_years': m['experience'] ?? 1,
                'address': m['address'] ?? '',
                'district': m['district'] ?? '',
                'city': m['city'] ?? '',
                'bank_details': {'account_number': m['bank_account'], 'upi_id': m['upi_id']},
                'service_area': {},
                'submitted_profile': m,
                'verification_status': m['verification_status'] ?? (m['is_verified'] == true ? 'approved' : 'pending_review'),
                'is_verified': m['is_verified'] == true,
                'is_active': m['is_active'] != false,
                'rejection_reason': m['rejection_reason'] ?? '',
                'submitted_at': m['created_at'],
                'reviewed_at': m['updated_at'],
              };
            }
          }
        } catch (_) {}

        // 4. Query delivery_partners (fallback)
        try {
          final dpData = await Supabase.instance.client
              .from('delivery_partners')
              .select()
              .order('created_at', ascending: false);
          for (var item in (dpData as List)) {
            final m = Map<String, dynamic>.from(item as Map);
            final idStr = 'del_${m['id']}';
            if (!partnerMap.containsKey(idStr)) {
              partnerMap[idStr] = {
                'id': m['id'],
                'application_no': '#DEL-${m['id']}',
                'partner_id': m['id'],
                'user_id': m['user_id'],
                'full_name': m['full_name'] ?? 'Delivery Partner',
                'phone': m['phone'] ?? '-',
                'email': '',
                'profile_photo_url': '',
                'category': 'delivery_partner',
                'additional_categories': [],
                'skills': [m['vehicle_type'] ?? 'Delivery'],
                'experience_years': 1,
                'address': '',
                'district': '',
                'city': '',
                'bank_details': {},
                'service_area': {},
                'submitted_profile': m,
                'verification_status': m['is_verified'] == true ? 'approved' : 'pending_review',
                'is_verified': m['is_verified'] == true,
                'is_active': m['is_active'] != false,
                'rejection_reason': '',
                'submitted_at': m['created_at'],
                'reviewed_at': m['updated_at'],
              };
            }
          }
        } catch (_) {}

        list = partnerMap.values.toList();
      }

      if (mounted) {
        setState(() {
          _allApplications = list;
          _loading = false;
          _errorMessage = null;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _errorMessage = 'Failed to fetch partner registration requests: ${e.toString()}';
        });
      }
    }
  }

  Future<void> _reviewApplication(
    int appId, {
    required String action, // 'approve', 'reject', 'request_changes'
    required String notes,
  }) async {
    final tr = Provider.of<LanguageProvider>(context, listen: false).tr;
    setState(() => _busyIds.add(appId));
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

      final actionMsg = switch (action) {
        'approve' => 'Partner application successfully APPROVED & VERIFIED.',
        'reject' => 'Partner application REJECTED.',
        'request_changes' => 'Correction feedback sent to partner.',
        _ => 'Application status updated.',
      };

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 4),
          backgroundColor: action == 'approve' ? const Color(0xFF16A34A) : action == 'reject' ? Colors.red[800] : const Color(0xFF2563EB),
          content: Text(actionMsg, style: const TextStyle(fontWeight: FontWeight.w600)),
        ),
      );
      await _loadApplications(silent: true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 4),
            backgroundColor: Colors.red[800],
            content: Text('Action failed: ${e.toString()}'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busyIds.remove(appId));
    }
  }

  // --- Counts Calculation ---
  int get _pendingCount => _allApplications.where((a) {
        final st = (a['verification_status'] ?? 'pending_review').toString().toLowerCase();
        return st == 'pending_review' || st == 'submitted' || st == 'incomplete';
      }).length;

  int get _verifiedCount => _allApplications.where((a) {
        final st = (a['verification_status'] ?? '').toString().toLowerCase();
        return st == 'approved' || a['is_verified'] == true;
      }).length;

  int get _rejectedCount => _allApplications.where((a) {
        final st = (a['verification_status'] ?? '').toString().toLowerCase();
        return st == 'rejected';
      }).length;

  int get _totalCount => _allApplications.length;

  // --- Category & District Extraction for Filter Dropdowns ---
  List<String> get _categoriesList {
    final set = <String>{};
    for (var a in _allApplications) {
      final cat = (a['category'] ?? '').toString().trim();
      if (cat.isNotEmpty) set.add(cat);
    }
    return ['all', ...set.toList()..sort()];
  }

  List<String> get _districtsList {
    final set = <String>{};
    for (var a in _allApplications) {
      final dist = (a['district'] ?? '').toString().trim();
      if (dist.isNotEmpty) set.add(dist);
    }
    return ['all', ...set.toList()..sort()];
  }

  // --- Filtering & Sorting ---
  List<Map<String, dynamic>> _filteredListForTab(_TabFilter tab) {
    var list = _allApplications.where((app) {
      final status = (app['verification_status'] ?? 'pending_review').toString().toLowerCase();
      final isVerified = app['is_verified'] == true;

      switch (tab) {
        case _TabFilter.pending:
          if (status != 'pending_review' && status != 'submitted' && status != 'incomplete') {
            return false;
          }
          break;
        case _TabFilter.verified:
          if (status != 'approved' && !isVerified) return false;
          break;
        case _TabFilter.rejected:
          if (status != 'rejected') return false;
          break;
        case _TabFilter.all:
          break;
      }

      // Search Query
      if (_searchQuery.isNotEmpty) {
        final q = _searchQuery.toLowerCase();
        final name = (app['full_name'] ?? '').toString().toLowerCase();
        final phone = (app['phone'] ?? '').toString().toLowerCase();
        final appNo = (app['application_no'] ?? '').toString().toLowerCase();
        final pId = (app['partner_id'] ?? '').toString().toLowerCase();
        if (!name.contains(q) && !phone.contains(q) && !appNo.contains(q) && !pId.contains(q)) {
          return false;
        }
      }

      // Category Filter
      if (_selectedCategory != 'all') {
        final cat = (app['category'] ?? '').toString().toLowerCase();
        if (cat != _selectedCategory.toLowerCase()) return false;
      }

      // District Filter
      if (_selectedDistrict != 'all') {
        final dist = (app['district'] ?? '').toString().toLowerCase();
        if (dist != _selectedDistrict.toLowerCase()) return false;
      }

      return true;
    }).toList();

    // Sorting
    list.sort((a, b) {
      if (_sortBy == 'name_asc') {
        final nameA = (a['full_name'] ?? '').toString();
        final nameB = (b['full_name'] ?? '').toString();
        return nameA.compareTo(nameB);
      }
      final dateA = DateTime.tryParse(a['submitted_at']?.toString() ?? '') ?? DateTime(2000);
      final dateB = DateTime.tryParse(b['submitted_at']?.toString() ?? '') ?? DateTime(2000);

      if (_sortBy == 'oldest') {
        return dateA.compareTo(dateB);
      }
      // default: newest
      return dateB.compareTo(dateA);
    });

    return list;
  }

  // --- Details Modal Drawer ---
  void _showApplicationDetailsModal(Map<String, dynamic> app) {
    final appId = _asInt(app['id']);
    final appNo = app['application_no']?.toString() ?? '#APP-$appId';
    final partnerId = app['partner_id']?.toString() ?? '$appId';
    final name = (app['full_name'] ?? 'Unnamed Partner').toString().trim();
    final phone = (app['phone'] ?? '-').toString().trim();
    final email = (app['email'] ?? 'Not Provided').toString().trim();
    final category = (app['category'] ?? 'General Service').toString();
    final status = (app['verification_status'] ?? 'pending_review').toString();
    final address = (app['address'] ?? '-').toString();
    final district = (app['district'] ?? '-').toString();
    final city = (app['city'] ?? '-').toString();
    final expYears = app['experience_years'] ?? 1;

    final Map<String, dynamic> subProfile = (app['submitted_profile'] is Map)
        ? Map<String, dynamic>.from(app['submitted_profile'] as Map)
        : <String, dynamic>{};
    final pinCode = subProfile['pincode']?.toString() ?? subProfile['pin_code']?.toString() ?? 'Not Provided';
    final serviceDesc = subProfile['description']?.toString() ?? subProfile['bio']?.toString() ?? 'No description provided.';
    final workingHours = subProfile['working_hours']?.toString() ?? subProfile['schedule']?.toString() ?? 'Standard Business Hours (9 AM - 7 PM)';
    final coverageArea = subProfile['coverage_area']?.toString() ?? '$city, $district (Radius: 15 KM)';

    List<String> skills = [];
    if (app['skills'] is List) {
      skills = (app['skills'] as List).map((e) => e.toString()).toList();
    } else if (subProfile['skills'] is List) {
      skills = (subProfile['skills'] as List).map((e) => e.toString()).toList();
    }

    final submittedAtFormatted = app['submitted_at'] != null
        ? DateFormat('d MMMM yyyy, h:mm a').format(DateTime.parse(app['submitted_at'].toString()).toLocal())
        : 'Recently';

    final reviewedAtFormatted = app['reviewed_at'] != null
        ? DateFormat('d MMMM yyyy, h:mm a').format(DateTime.parse(app['reviewed_at'].toString()).toLocal())
        : 'Not Reviewed Yet';

    final rejectionReason = app['rejection_reason']?.toString() ?? '';

    final notesCtrl = TextEditingController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: DraggableScrollableSheet(
          initialChildSize: 0.88,
          maxChildSize: 0.96,
          minChildSize: 0.5,
          expand: false,
          builder: (_, scrollCtrl) => Column(
            children: [
              // Header Drag Handle & Title
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                decoration: const BoxDecoration(
                  border: Border(bottom: BorderSide(color: Color(0xFFE2E8F0))),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 24,
                      backgroundColor: const Color(0xFF2563EB),
                      child: Text(
                        name.isNotEmpty ? name[0].toUpperCase() : 'P',
                        style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
                              ),
                              const SizedBox(width: 10),
                              _statusBadge(status),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text('App ID: $appNo  •  Partner ID: #P-$partnerId  •  $phone', style: TextStyle(color: Colors.grey[700], fontSize: 13)),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
              ),

              // Scrollable Body Content
              Expanded(
                child: ListView(
                  controller: scrollCtrl,
                  padding: const EdgeInsets.all(24),
                  children: [
                    // SECTION A: PERSONAL DETAILS
                    _sectionHeader('SECTION A: PERSONAL DETAILS', Icons.person_outline, const Color(0xFF2563EB)),
                    _detailGrid([
                      _kv('Full Name', name),
                      _kv('Mobile Number', phone),
                      _kv('Email Address', email),
                      _kv('Complete Address', address),
                      _kv('District', district),
                      _kv('City / Town', city),
                      _kv('PIN Code', pinCode),
                    ]),

                    const SizedBox(height: 24),

                    // SECTION B: PROFESSIONAL DETAILS
                    _sectionHeader('SECTION B: PROFESSIONAL DETAILS', Icons.work_outline, const Color(0xFF0284C7)),
                    _detailGrid([
                      _kv('Primary Category', category.toUpperCase()),
                      _kv('Additional Skills', skills.isEmpty ? 'General' : skills.join(', ')),
                      _kv('Years of Experience', '$expYears Years'),
                      _kv('Service Coverage Area', coverageArea),
                      _kv('Working Hours / Availability', workingHours),
                      _kv('Service Description', serviceDesc),
                    ]),

                    const SizedBox(height: 24),

                    // SECTION C: VERIFICATION DOCUMENTS & BANK DETAILS
                    _sectionHeader('SECTION C: VERIFICATION DOCUMENTS & BANK DETAILS', Icons.verified_user_outlined, const Color(0xFF16A34A)),
                    _buildDocumentsAndBankCard(app['bank_details'], subProfile),

                    const SizedBox(height: 24),

                    // SECTION D: APPLICATION INFORMATION & HISTORY
                    _sectionHeader('SECTION D: APPLICATION INFORMATION & HISTORY', Icons.history, const Color(0xFF6B7280)),
                    _detailGrid([
                      _kv('Application Number', appNo),
                      _kv('Registration Date', submittedAtFormatted),
                      _kv('Current Verification Status', status.toUpperCase()),
                      _kv('Last Reviewed Timestamp', reviewedAtFormatted),
                      if (rejectionReason.isNotEmpty) _kv('Previous Admin Notes', rejectionReason),
                    ]),

                    const SizedBox(height: 24),
                    const Divider(height: 1),
                    const SizedBox(height: 16),

                    // ADMIN ACTION INPUT & BUTTONS
                    const Text('Admin Review & Approval Action', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF1E293B))),
                    const SizedBox(height: 6),
                    const Text('Select an approval outcome below. Rejection or Correction requests require feedback notes.', style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B))),
                    const SizedBox(height: 12),
                    TextField(
                      controller: notesCtrl,
                      maxLines: 2,
                      decoration: InputDecoration(
                        labelText: 'Admin Feedback / Review Notes',
                        hintText: 'Enter reason for rejection or details needing correction...',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        filled: true,
                        fillColor: const Color(0xFFF8FAFC),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        ElevatedButton.icon(
                          onPressed: () {
                            Navigator.pop(ctx);
                            if (appId != null) {
                              _reviewApplication(
                                appId,
                                action: 'approve',
                                notes: notesCtrl.text.trim().isEmpty ? 'Partner application approved by admin.' : notesCtrl.text.trim(),
                              );
                            }
                          },
                          icon: const Icon(Icons.check_circle_rounded),
                          label: const Text('APPROVE PARTNER'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF16A34A),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                        ElevatedButton.icon(
                          onPressed: () {
                            if (notesCtrl.text.trim().isEmpty) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Please enter a feedback note specifying required corrections.'), backgroundColor: Color(0xFFD97706)),
                              );
                              return;
                            }
                            Navigator.pop(ctx);
                            if (appId != null) {
                              _reviewApplication(
                                appId,
                                action: 'request_changes',
                                notes: notesCtrl.text.trim(),
                              );
                            }
                          },
                          icon: const Icon(Icons.edit_note_rounded),
                          label: const Text('REQUEST CORRECTIONS'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFD97706),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: () {
                            if (notesCtrl.text.trim().isEmpty) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Please enter a rejection reason before rejecting.'), backgroundColor: Colors.red),
                              );
                              return;
                            }
                            Navigator.pop(ctx);
                            if (appId != null) {
                              _reviewApplication(
                                appId,
                                action: 'reject',
                                notes: notesCtrl.text.trim(),
                              );
                            }
                          },
                          icon: const Icon(Icons.cancel_rounded),
                          label: const Text('REJECT APPLICATION'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFFDC2626),
                            side: const BorderSide(color: Color(0xFFDC2626)),
                            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionHeader(String title, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border(left: BorderSide(color: color, width: 4)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 8),
          Text(title, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: color, letterSpacing: 0.5)),
        ],
      ),
    );
  }

  Widget _detailGrid(List<Widget> items) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Wrap(
        spacing: 20,
        runSpacing: 10,
        children: items,
      ),
    );
  }

  Widget _kv(String label, String value) {
    return SizedBox(
      width: 260,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B), fontWeight: FontWeight.w500)),
          const SizedBox(height: 2),
          Text(value, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: Color(0xFF0F172A))),
        ],
      ),
    );
  }

  Widget _buildDocumentsAndBankCard(dynamic bankDetails, Map<String, dynamic> subProfile) {
    String accountNo = 'Not Provided';
    String bankName = 'Not Provided';
    String ifsc = 'Not Provided';
    String upi = 'Not Provided';

    if (bankDetails is Map) {
      if (bankDetails['account_number'] != null) accountNo = bankDetails['account_number'].toString();
      if (bankDetails['bank_name'] != null) bankName = bankDetails['bank_name'].toString();
      if (bankDetails['ifsc_code'] != null) ifsc = bankDetails['ifsc_code'].toString();
      if (bankDetails['upi_id'] != null) upi = bankDetails['upi_id'].toString();
    }

    final idProofUrl = subProfile['id_proof_url']?.toString() ?? subProfile['aadhaar_url']?.toString();
    final addressProofUrl = subProfile['address_proof_url']?.toString();
    final certUrl = subProfile['certificate_url']?.toString();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Bank Account Verification Details', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Color(0xFF334155))),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: _kv('Bank Name', bankName)),
              Expanded(child: _kv('Account No.', accountNo)),
              Expanded(child: _kv('IFSC Code', ifsc)),
              Expanded(child: _kv('UPI ID', upi)),
            ],
          ),
          const Divider(height: 24),
          const Text('Submitted Verification Documents', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Color(0xFF334155))),
          const SizedBox(height: 10),
          Wrap(
            spacing: 12,
            runSpacing: 10,
            children: [
              _docPreviewButton('Identity Proof (Aadhaar / ID)', idProofUrl),
              _docPreviewButton('Address Proof Document', addressProofUrl),
              _docPreviewButton('Skill / Professional Certificate', certUrl),
            ],
          ),
        ],
      ),
    );
  }

  Widget _docPreviewButton(String label, String? url) {
    final hasDoc = url != null && url.isNotEmpty;
    return OutlinedButton.icon(
      onPressed: () {
        if (!hasDoc) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('No $label document uploaded.')),
          );
          return;
        }
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(label),
            content: SizedBox(
              width: 400,
              height: 400,
              child: Image.network(
                url,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => const Center(child: Text('Failed to load document image.')),
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
            ],
          ),
        );
      },
      icon: Icon(hasDoc ? Icons.description_outlined : Icons.hide_source_outlined, size: 16),
      label: Text(label),
      style: OutlinedButton.styleFrom(
        foregroundColor: hasDoc ? const Color(0xFF2563EB) : Colors.grey,
        side: BorderSide(color: hasDoc ? const Color(0xFF2563EB) : Colors.grey[300]!),
      ),
    );
  }

  static int? _asInt(Object? v) {
    if (v is int) return v;
    if (v is num) return v.toInt();
    return int.tryParse('$v');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Service Partner Verification Portal', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
            Text('Review, verify and manage registered service professionals', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w400, color: Color(0xFFE2E8F0))),
          ],
        ),
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: 'Refresh Application Database',
            onPressed: _loading ? null : () => _loadApplications(),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Navigation Tabs with Count Badges
          Container(
            color: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TabBar(
              controller: _tabController,
              isScrollable: true,
              labelColor: const Color(0xFF2563EB),
              unselectedLabelColor: const Color(0xFF64748B),
              indicatorColor: const Color(0xFF2563EB),
              indicatorWeight: 3,
              labelStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
              unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
              onTap: (_) => setState(() {}),
              tabs: [
                Tab(child: _tabHeaderWithBadge('Pending Approvals', _pendingCount, const Color(0xFFD97706))),
                Tab(child: _tabHeaderWithBadge('Verified Partners', _verifiedCount, const Color(0xFF16A34A))),
                Tab(child: _tabHeaderWithBadge('Rejected Applications', _rejectedCount, const Color(0xFFDC2626))),
                Tab(child: _tabHeaderWithBadge('All Partners', _totalCount, const Color(0xFF2563EB))),
              ],
            ),
          ),
          const Divider(height: 1, color: Color(0xFFE2E8F0)),

          // Search Toolbar & Filters
          _buildFilterToolbar(),
          const Divider(height: 1, color: Color(0xFFE2E8F0)),

          // Tab Content View
          Expanded(
            child: _loading
                ? OneDistrictShimmerSkeleton.list()
                : _errorMessage != null
                    ? _buildErrorWidget()
                    : TabBarView(
                        controller: _tabController,
                        children: [
                          _buildApplicationsTable(_TabFilter.pending),
                          _buildApplicationsTable(_TabFilter.verified),
                          _buildApplicationsTable(_TabFilter.rejected),
                          _buildApplicationsTable(_TabFilter.all),
                        ],
                      ),
          ),
        ],
      ),
    );
  }

  Widget _tabHeaderWithBadge(String title, int count, Color badgeColor) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(title),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(
            color: badgeColor,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            '$count',
            style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w900),
          ),
        ),
      ],
    );
  }

  Widget _buildFilterToolbar() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Wrap(
        spacing: 12,
        runSpacing: 10,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          // Search Input
          SizedBox(
            width: 280,
            child: TextField(
              controller: _searchCtrl,
              onChanged: (v) => setState(() => _searchQuery = v.trim()),
              decoration: InputDecoration(
                isDense: true,
                hintText: 'Search by Name, Mobile or App ID',
                prefixIcon: const Icon(Icons.search, size: 20),
                suffixIcon: _searchQuery.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.clear, size: 18),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() => _searchQuery = '');
                        },
                      ),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                filled: true,
                fillColor: const Color(0xFFF8FAFC),
              ),
            ),
          ),

          // Category Dropdown
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFCBD5E1)),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: _selectedCategory,
                icon: const Icon(Icons.arrow_drop_down),
                style: const TextStyle(fontSize: 13, color: Color(0xFF1E293B), fontWeight: FontWeight.w600),
                onChanged: (v) => setState(() => _selectedCategory = v ?? 'all'),
                items: _categoriesList.map((cat) {
                  return DropdownMenuItem(
                    value: cat,
                    child: Text(cat == 'all' ? 'All Categories' : cat.toUpperCase()),
                  );
                }).toList(),
              ),
            ),
          ),

          // District Dropdown
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFCBD5E1)),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: _selectedDistrict,
                icon: const Icon(Icons.arrow_drop_down),
                style: const TextStyle(fontSize: 13, color: Color(0xFF1E293B), fontWeight: FontWeight.w600),
                onChanged: (v) => setState(() => _selectedDistrict = v ?? 'all'),
                items: _districtsList.map((dist) {
                  return DropdownMenuItem(
                    value: dist,
                    child: Text(dist == 'all' ? 'All Districts' : dist),
                  );
                }).toList(),
              ),
            ),
          ),

          // Sort Dropdown
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFCBD5E1)),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: _sortBy,
                icon: const Icon(Icons.sort),
                style: const TextStyle(fontSize: 13, color: Color(0xFF1E293B), fontWeight: FontWeight.w600),
                onChanged: (v) => setState(() => _sortBy = v ?? 'newest'),
                items: const [
                  DropdownMenuItem(value: 'newest', child: Text('Newest Registrations')),
                  DropdownMenuItem(value: 'oldest', child: Text('Oldest Registrations')),
                  DropdownMenuItem(value: 'name_asc', child: Text('Partner Name (A-Z)')),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorWidget() {
    return Center(
      child: Container(
        constraints: const BoxConstraints(maxWidth: 500),
        margin: const EdgeInsets.all(24),
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.red[200]!),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline_rounded, color: Colors.red, size: 48),
            const SizedBox(height: 12),
            const Text('Database Connection / Query Error', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.red)),
            const SizedBox(height: 8),
            Text(_errorMessage ?? 'An error occurred while fetching partner applications.', textAlign: TextAlign.center, style: const TextStyle(fontSize: 12.5, color: Color(0xFF64748B))),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: _loadApplications,
              icon: const Icon(Icons.refresh),
              label: const Text('Retry Connection'),
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2563EB), foregroundColor: Colors.white),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildApplicationsTable(_TabFilter tab) {
    final list = _filteredListForTab(tab);

    if (list.isEmpty) {
      final tabName = switch (tab) {
        _TabFilter.pending => 'pending approval',
        _TabFilter.verified => 'verified partner',
        _TabFilter.rejected => 'rejected',
        _TabFilter.all => 'registered partner',
      };
      return RefreshIndicator(
        onRefresh: () => _loadApplications(),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            const SizedBox(height: 100),
            const Icon(Icons.assignment_ind_outlined, size: 64, color: Color(0xFFCBD5E1)),
            const SizedBox(height: 14),
            Center(
              child: Text(
                'No $tabName applications found matching your current filter.',
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Color(0xFF64748B)),
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => _loadApplications(),
      child: LayoutBuilder(
        builder: (context, constraints) {
          // SingleChildScrollView with DataTable for responsive Web & Mobile layout
          return SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            child: Container(
              width: constraints.maxWidth < 1000 ? 1000 : constraints.maxWidth,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFE2E8F0)),
                boxShadow: const [BoxShadow(color: Color(0x0A000000), blurRadius: 10, offset: Offset(0, 4))],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: DataTable(
                  headingRowColor: WidgetStateProperty.all(const Color(0xFFF1F5F9)),
                  headingRowHeight: 46,
                  dataRowMinHeight: 60,
                  dataRowMaxHeight: 68,
                  columns: const [
                    DataColumn(label: Text('Partner Name', style: TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF1E293B)))),
                    DataColumn(label: Text('Mobile', style: TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF1E293B)))),
                    DataColumn(label: Text('Partner / App ID', style: TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF1E293B)))),
                    DataColumn(label: Text('Category', style: TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF1E293B)))),
                    DataColumn(label: Text('District', style: TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF1E293B)))),
                    DataColumn(label: Text('City / Town', style: TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF1E293B)))),
                    DataColumn(label: Text('Registration Date', style: TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF1E293B)))),
                    DataColumn(label: Text('Status', style: TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF1E293B)))),
                    DataColumn(label: Text('Action', style: TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF1E293B)))),
                  ],
                  rows: list.map((app) {
                    final appId = _asInt(app['id']);
                    final appNo = app['application_no']?.toString() ?? '#APP-$appId';
                    final name = (app['full_name'] ?? 'Unnamed Partner').toString().trim();
                    final phone = (app['phone'] ?? '-').toString().trim();
                    final category = (app['category'] ?? 'General').toString();
                    final district = (app['district'] ?? '-').toString();
                    final city = (app['city'] ?? '-').toString();
                    final status = (app['verification_status'] ?? 'pending_review').toString();
                    final isBusy = appId != null && _busyIds.contains(appId);

                    final regDateFormatted = app['submitted_at'] != null
                        ? DateFormat('d MMM yyyy').format(DateTime.parse(app['submitted_at'].toString()).toLocal())
                        : '-';

                    return DataRow(
                      cells: [
                        DataCell(
                          Row(
                            children: [
                              CircleAvatar(
                                radius: 16,
                                backgroundColor: const Color(0xFF2563EB),
                                child: Text(
                                  name.isNotEmpty ? name[0].toUpperCase() : 'P',
                                  style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Text(name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5, color: Color(0xFF0F172A))),
                            ],
                          ),
                        ),
                        DataCell(Text(phone, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600))),
                        DataCell(Text(appNo, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Color(0xFF2563EB)))),
                        DataCell(
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(category.toUpperCase(), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF334155))),
                          ),
                        ),
                        DataCell(Text(district, style: const TextStyle(fontSize: 13))),
                        DataCell(Text(city, style: const TextStyle(fontSize: 13))),
                        DataCell(Text(regDateFormatted, style: const TextStyle(fontSize: 12.5, color: Color(0xFF64748B)))),
                        DataCell(_statusBadge(status)),
                        DataCell(
                          isBusy
                              ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                              : ElevatedButton.icon(
                                  onPressed: () => _showApplicationDetailsModal(app),
                                  icon: const Icon(Icons.assignment_ind, size: 14),
                                  label: const Text('View Application', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF2563EB),
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                  ),
                                ),
                        ),
                      ],
                    );
                  }).toList(),
                ),
              ),
            ),
          );
        },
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
        label = 'APPROVED';
        break;
      case 'rejected':
        bg = const Color(0xFFFEE2E2);
        fg = const Color(0xFFB91C1C);
        label = 'REJECTED';
        break;
      case 'changes_requested':
        bg = const Color(0xFFFEF3C7);
        fg = const Color(0xFFB45309);
        label = 'CHANGES REQUESTED';
        break;
      default:
        bg = const Color(0xFFEFF6FF);
        fg = const Color(0xFF1D4ED8);
        label = 'PENDING REVIEW';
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
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
          color: fg,
          letterSpacing: 0.3,
        ),
      ),
    );
  }
}
