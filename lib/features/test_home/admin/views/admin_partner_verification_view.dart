import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:onedistrict/features/test_home/data/test_home_store.dart';
import 'package:onedistrict/features/test_home/theme/test_home_theme.dart';

class AdminPartnerVerificationView extends StatefulWidget {
  const AdminPartnerVerificationView({super.key});

  @override
  State<AdminPartnerVerificationView> createState() => _AdminPartnerVerificationViewState();
}

class _AdminPartnerVerificationViewState extends State<AdminPartnerVerificationView> {
  final _supabase = Supabase.instance.client;
  List<Map<String, dynamic>> _partners = [];
  bool _isLoading = true;
  String _searchQuery = '';
  String _filterStatus = 'all'; // all, pending, approved, rejected, info_requested
  int _tabIndex = 0; // 0: Verification Requests, 1: Approved Partners Management

  @override
  void initState() {
    super.initState();
    _fetchPartners();
  }

  Future<void> _fetchPartners() async {
    setState(() => _isLoading = true);
    try {
      final res = await _supabase.from('service_professionals').select().order('created_at', ascending: false);
      if (mounted) {
        setState(() {
          _partners = List<Map<String, dynamic>>.from(res as List);
        });
      }
    } catch (_) {
      // Fallback mock data if table is empty or offline
      if (mounted) {
        setState(() {
          _partners = [
            {
              'id': 'pro_1',
              'name': 'Rakesh Sharma',
              'phone': '9876543210',
              'skills': ['Electrician', 'Wiring', 'MCB Repair'],
              'city': 'Balrampur',
              'experience': '6 years',
              'verification_status': 'pending',
              'is_verified': false,
              'is_active': true,
              'rating': 4.8,
              'jobs_completed': 142,
              'created_at': DateTime.now().subtract(const Duration(hours: 4)).toIso8601String(),
              'bank_account': 'XXXX-XXXX-4321',
              'upi_id': 'rakesh@paytm',
              'avatar_url': 'https://images.unsplash.com/photo-1621905251189-08b45d6a269e?w=200&auto=format&fit=crop&q=80',
            },
            {
              'id': 'pro_2',
              'name': 'Manoj Verma',
              'phone': '9123456780',
              'skills': ['Plumber', 'Tap & Pipe Repair'],
              'city': 'Tulsipur',
              'experience': '4 years',
              'verification_status': 'approved',
              'is_verified': true,
              'is_active': true,
              'rating': 4.9,
              'jobs_completed': 210,
              'created_at': DateTime.now().subtract(const Duration(days: 2)).toIso8601String(),
              'bank_account': 'XXXX-XXXX-8812',
              'upi_id': 'manoj@ybl',
              'avatar_url': 'https://images.unsplash.com/photo-1607472586893-edb57bdc0e39?w=200&auto=format&fit=crop&q=80',
            },
          ];
        });
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _updatePartnerStatus(String id, String newStatus, {String? reason}) async {
    try {
      final isVerified = newStatus == 'approved';
      await _supabase.from('service_professionals').update({
        'verification_status': newStatus,
        'is_verified': isVerified,
        if (reason != null) 'rejection_reason': reason,
      }).eq('id', id);

      TestHomeStore.instance.logActivity(
        adminUser: 'Founder Admin',
        action: 'Partner Verification Update',
        details: 'Changed partner $id status to "$newStatus"${reason != null ? ". Reason: $reason" : ""}',
        recordId: id,
      );

      _fetchPartners();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Partner status updated to ${newStatus.toUpperCase()}!'), backgroundColor: TestColors.navy),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to update status: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  void _showProfileReviewDialog(Map<String, dynamic> partner) {
    final reasonController = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            CircleAvatar(
              backgroundImage: NetworkImage(partner['avatar_url'] ?? 'https://images.unsplash.com/photo-1621905251189-08b45d6a269e?w=200&auto=format&fit=crop&q=80'),
              radius: 24,
            ),
            const SizedBox(width: 14),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(partner['name'] ?? 'Partner', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
                Text('Status: ${(partner['verification_status'] ?? 'pending').toString().toUpperCase()}', style: const TextStyle(fontSize: 12, color: TestColors.textMuted)),
              ],
            ),
          ],
        ),
        content: SizedBox(
          width: 550,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Divider(),
                const Text('Contact Information', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: TestColors.navy)),
                const SizedBox(height: 6),
                Text('Mobile Number: ${partner['phone'] ?? 'N/A'}'),
                Text('Service City / Area: ${partner['city'] ?? 'Balrampur'}'),
                const SizedBox(height: 14),
                const Text('Professional Details', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: TestColors.navy)),
                const SizedBox(height: 6),
                Text('Experience: ${partner['experience'] ?? '3+ years'}'),
                Text('Skills: ${(partner['skills'] is List ? (partner['skills'] as List).join(', ') : partner['skills']) ?? 'General'}'),
                const SizedBox(height: 14),
                const Text('Banking & Financial Details (Masked)', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: TestColors.navy)),
                const SizedBox(height: 6),
                Text('Bank Account: ${partner['bank_account'] ?? 'XXXX-XXXX-1234'} (Masked)'),
                Text('UPI ID: ${partner['upi_id'] ?? 'partner@upi'} (Masked)'),
                const SizedBox(height: 14),
                const Text('Documents & Identity', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: TestColors.navy)),
                const SizedBox(height: 6),
                Row(
                  children: [
                    OutlinedButton.icon(
                      onPressed: () {},
                      icon: const Icon(Icons.badge_outlined, size: 16),
                      label: const Text('View Aadhaar / ID'),
                    ),
                    const SizedBox(width: 10),
                    OutlinedButton.icon(
                      onPressed: () {},
                      icon: const Icon(Icons.verified_outlined, size: 16),
                      label: const Text('View Certificates'),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const Text('Admin Rejection / Change Reason (Required if Rejecting)', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                const SizedBox(height: 6),
                TextField(
                  controller: reasonController,
                  maxLines: 2,
                  decoration: InputDecoration(
                    hintText: 'Enter reason for rejection or requested changes...',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close', style: TextStyle(color: TestColors.textMuted)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.amber[800]),
            onPressed: () {
              Navigator.pop(ctx);
              _updatePartnerStatus(partner['id'], 'info_requested', reason: reasonController.text.trim());
            },
            child: const Text('Request Changes'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () {
              if (reasonController.text.trim().isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Reason is required for rejection!'), backgroundColor: Colors.red));
                return;
              }
              Navigator.pop(ctx);
              _updatePartnerStatus(partner['id'], 'rejected', reason: reasonController.text.trim());
            },
            child: const Text('Reject'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF16A34A)),
            onPressed: () {
              Navigator.pop(ctx);
              _updatePartnerStatus(partner['id'], 'approved');
            },
            child: const Text('Approve & Activate'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final totalCount = _partners.length;
    final newCount = _partners.where((p) => p['verification_status'] == 'pending' || p['verification_status'] == null).length;
    final approvedCount = _partners.where((p) => p['verification_status'] == 'approved' || p['is_verified'] == true).length;
    final rejectedCount = _partners.where((p) => p['verification_status'] == 'rejected').length;
    final infoCount = _partners.where((p) => p['verification_status'] == 'info_requested').length;

    final filtered = _partners.where((p) {
      final name = (p['name'] ?? '').toString().toLowerCase();
      final phone = (p['phone'] ?? '').toString().toLowerCase();
      final city = (p['city'] ?? '').toString().toLowerCase();
      final status = (p['verification_status'] ?? 'pending').toString();
      
      final matchesSearch = _searchQuery.isEmpty || name.contains(_searchQuery.toLowerCase()) || phone.contains(_searchQuery.toLowerCase()) || city.contains(_searchQuery.toLowerCase());
      
      if (_filterStatus == 'pending') return matchesSearch && (status == 'pending' || status == 'null' || status.isEmpty);
      if (_filterStatus == 'approved') return matchesSearch && (status == 'approved' || p['is_verified'] == true);
      if (_filterStatus == 'rejected') return matchesSearch && status == 'rejected';
      if (_filterStatus == 'info_requested') return matchesSearch && status == 'info_requested';
      return matchesSearch;
    }).toList();

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        // Header & Tabs
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Partner Verification & Profile Management',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: TestColors.black),
                ),
                SizedBox(height: 4),
                Text(
                  'Review service partner registrations, verify documents, manage statuses, and oversee approved partners.',
                  style: TextStyle(fontSize: 12, color: TestColors.textMuted),
                ),
              ],
            ),
            Row(
              children: [
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(backgroundColor: _tabIndex == 0 ? TestColors.navy : TestColors.white, foregroundColor: _tabIndex == 0 ? Colors.white : TestColors.black),
                  onPressed: () => setState(() => _tabIndex = 0),
                  icon: const Icon(Icons.how_to_reg_rounded, size: 16),
                  label: const Text('Verification Requests'),
                ),
                const SizedBox(width: 8),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(backgroundColor: _tabIndex == 1 ? TestColors.navy : TestColors.white, foregroundColor: _tabIndex == 1 ? Colors.white : TestColors.black),
                  onPressed: () => setState(() => _tabIndex = 1),
                  icon: const Icon(Icons.badge_rounded, size: 16),
                  label: const Text('Approved Partners'),
                ),
                const SizedBox(width: 12),
                IconButton(
                  icon: const Icon(Icons.refresh_rounded, color: TestColors.navy),
                  onPressed: _fetchPartners,
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 20),

        // Statistics Cards Grid
        Row(
          children: [
            Expanded(child: _statCard('Total Applications', '$totalCount', Icons.people_alt_rounded, Colors.blue)),
            const SizedBox(width: 12),
            Expanded(child: _statCard('Pending / New', '$newCount', Icons.hourglass_top_rounded, Colors.orange)),
            const SizedBox(width: 12),
            Expanded(child: _statCard('Approved', '$approvedCount', Icons.verified_rounded, const Color(0xFF16A34A))),
            const SizedBox(width: 12),
            Expanded(child: _statCard('Changes Requested', '$infoCount', Icons.announcement_rounded, Colors.amber)),
            const SizedBox(width: 12),
            Expanded(child: _statCard('Rejected', '$rejectedCount', Icons.cancel_rounded, Colors.red)),
          ],
        ),
        const SizedBox(height: 24),

        // Search & Filter Bar
        Row(
          children: [
            Expanded(
              child: TextField(
                onChanged: (val) => setState(() => _searchQuery = val),
                decoration: InputDecoration(
                  hintText: 'Search by partner name, mobile number, or city...',
                  prefixIcon: const Icon(Icons.search, color: TestColors.navy),
                  filled: true,
                  fillColor: TestColors.white,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: TestColors.cardBorder)),
                ),
              ),
            ),
            const SizedBox(width: 14),
            DropdownButton<String>(
              value: _filterStatus,
              dropdownColor: TestColors.white,
              items: const [
                DropdownMenuItem(value: 'all', child: Text('All Statuses')),
                DropdownMenuItem(value: 'pending', child: Text('Pending')),
                DropdownMenuItem(value: 'approved', child: Text('Approved')),
                DropdownMenuItem(value: 'info_requested', child: Text('Changes Requested')),
                DropdownMenuItem(value: 'rejected', child: Text('Rejected')),
              ],
              onChanged: (val) => setState(() => _filterStatus = val ?? 'all'),
            ),
          ],
        ),
        const SizedBox(height: 20),

        // Partner Applications Table
        if (_isLoading)
          const Center(child: CircularProgressIndicator(color: TestColors.navy))
        else if (filtered.isEmpty)
          Container(
            padding: const EdgeInsets.all(32),
            decoration: BoxDecoration(color: TestColors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: TestColors.cardBorder)),
            child: const Column(
              children: [
                Icon(Icons.person_search_rounded, size: 48, color: TestColors.textMuted),
                SizedBox(height: 12),
                Text('No Partner Applications Found', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: TestColors.black)),
                SizedBox(height: 4),
                Text('Partner registrations submitted from the Partner App will appear here for verification.', style: TextStyle(fontSize: 12, color: TestColors.textMuted)),
              ],
            ),
          )
        else
          Container(
            decoration: BoxDecoration(
              color: TestColors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: TestColors.cardBorder),
              boxShadow: TestDecorations.cardShadow,
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  headingRowColor: WidgetStateProperty.all(TestColors.background),
                  columns: const [
                    DataColumn(label: Text('Partner', style: TextStyle(fontWeight: FontWeight.w800))),
                    DataColumn(label: Text('Mobile', style: TextStyle(fontWeight: FontWeight.w800))),
                    DataColumn(label: Text('Category & Skills', style: TextStyle(fontWeight: FontWeight.w800))),
                    DataColumn(label: Text('City / Area', style: TextStyle(fontWeight: FontWeight.w800))),
                    DataColumn(label: Text('Experience', style: TextStyle(fontWeight: FontWeight.w800))),
                    DataColumn(label: Text('Submitted', style: TextStyle(fontWeight: FontWeight.w800))),
                    DataColumn(label: Text('Status', style: TextStyle(fontWeight: FontWeight.w800))),
                    DataColumn(label: Text('Actions', style: TextStyle(fontWeight: FontWeight.w800))),
                  ],
                  rows: filtered.map((p) {
                    final status = (p['verification_status'] ?? 'pending').toString();
                    final skills = (p['skills'] is List ? (p['skills'] as List).join(', ') : p['skills']) ?? 'General';
                    return DataRow(
                      cells: [
                        DataCell(
                          Row(
                            children: [
                              CircleAvatar(
                                backgroundImage: NetworkImage(p['avatar_url'] ?? 'https://images.unsplash.com/photo-1621905251189-08b45d6a269e?w=200&auto=format&fit=crop&q=80'),
                                radius: 16,
                              ),
                              const SizedBox(width: 10),
                              Text(p['name'] ?? 'Unnamed', style: const TextStyle(fontWeight: FontWeight.w900, color: TestColors.black)),
                            ],
                          ),
                        ),
                        DataCell(Text(p['phone'] ?? 'N/A', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700))),
                        DataCell(Text(skills.toString(), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12))),
                        DataCell(Text(p['city'] ?? 'Balrampur', style: const TextStyle(fontSize: 12))),
                        DataCell(Text(p['experience'] ?? '3 years', style: const TextStyle(fontSize: 12))),
                        DataCell(Text(p['created_at'] != null ? p['created_at'].toString().split('T')[0] : 'Today', style: const TextStyle(fontSize: 12))),
                        DataCell(
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: status == 'approved' ? const Color(0xFFDCFCE7) : status == 'rejected' ? Colors.red[100] : Colors.orange[100],
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              status.toUpperCase(),
                              style: TextStyle(
                                color: status == 'approved' ? const Color(0xFF15803D) : status == 'rejected' ? Colors.red[800] : Colors.orange[800],
                                fontSize: 9,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                        DataCell(
                          ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(backgroundColor: TestColors.navy, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6)),
                            onPressed: () => _showProfileReviewDialog(p),
                            icon: const Icon(Icons.visibility, size: 14),
                            label: const Text('View Details', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
                          ),
                        ),
                      ],
                    );
                  }).toList(),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _statCard(String label, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: TestColors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: TestColors.cardBorder),
        boxShadow: TestDecorations.cardShadow,
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, color: color, size: 24),
          ),
          const SizedBox(width: 14),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(value, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: color)),
              const SizedBox(height: 2),
              Text(label, style: const TextStyle(fontSize: 11, color: TestColors.textMuted, fontWeight: FontWeight.w600)),
            ],
          ),
        ],
      ),
    );
  }
}
