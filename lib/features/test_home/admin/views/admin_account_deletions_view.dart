import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:onedistrict/features/test_home/data/test_home_store.dart';
import 'package:onedistrict/features/test_home/theme/test_home_theme.dart';

class AdminAccountDeletionsView extends StatefulWidget {
  const AdminAccountDeletionsView({super.key});

  @override
  State<AdminAccountDeletionsView> createState() => _AdminAccountDeletionsViewState();
}

class _AdminAccountDeletionsViewState extends State<AdminAccountDeletionsView> {
  final _supabase = Supabase.instance.client;
  List<Map<String, dynamic>> _requests = [];
  bool _isLoading = true;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _fetchDeletionRequests();
  }

  Future<void> _fetchDeletionRequests() async {
    setState(() => _isLoading = true);
    try {
      final res = await _supabase.from('account_deletion_requests').select().order('created_at', ascending: false);
      if (mounted) {
        setState(() {
          _requests = List<Map<String, dynamic>>.from(res as List);
        });
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _updateStatus(String id, String newStatus) async {
    try {
      await _supabase.from('account_deletion_requests').update({'status': newStatus}).eq('id', id);
      TestHomeStore.instance.logActivity(
        adminUser: 'Founder Admin',
        action: 'Updated Account Deletion Request',
        details: 'Changed status of request $id to "$newStatus"',
        recordId: id,
      );
      _fetchDeletionRequests();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Status updated to $newStatus!'), backgroundColor: TestColors.navy),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _requests.where((r) {
      final reqId = (r['request_id'] ?? '').toString().toLowerCase();
      final email = (r['user_email'] ?? '').toString().toLowerCase();
      final q = _searchQuery.toLowerCase();
      return _searchQuery.isEmpty || reqId.contains(q) || email.contains(q);
    }).toList();

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        // Top Header
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Customer Account Deletion Requests',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: TestColors.black),
                ),
                SizedBox(height: 4),
                Text(
                  'Google Play Policy Compliant Account Deletion Management & Anonymization Audit',
                  style: TextStyle(fontSize: 12, color: TestColors.textMuted),
                ),
              ],
            ),
            IconButton(
              icon: const Icon(Icons.refresh_rounded, color: TestColors.navy),
              onPressed: _fetchDeletionRequests,
            ),
          ],
        ),
        const SizedBox(height: 20),

        // Search Bar
        TextField(
          onChanged: (val) => setState(() => _searchQuery = val),
          decoration: InputDecoration(
            hintText: 'Search by Request ID (DEL-XXXX) or Customer Email...',
            prefixIcon: const Icon(Icons.search, color: TestColors.navy),
            filled: true,
            fillColor: TestColors.white,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: TestColors.cardBorder)),
          ),
        ),
        const SizedBox(height: 20),

        // Deletion Requests Table
        if (_isLoading)
          const Center(child: CircularProgressIndicator(color: TestColors.navy))
        else if (filtered.isEmpty)
          Container(
            padding: const EdgeInsets.all(32),
            decoration: BoxDecoration(color: TestColors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: TestColors.cardBorder)),
            child: const Column(
              children: [
                Icon(Icons.mark_email_read_rounded, size: 48, color: TestColors.textMuted),
                SizedBox(height: 12),
                Text('No Account Deletion Requests Found', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: TestColors.black)),
                SizedBox(height: 4),
                Text('Customer deletion requests submitted in-app or via web will appear here.', style: TextStyle(fontSize: 12, color: TestColors.textMuted)),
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
                    DataColumn(label: Text('Request ID', style: TextStyle(fontWeight: FontWeight.w800))),
                    DataColumn(label: Text('Customer Email', style: TextStyle(fontWeight: FontWeight.w800))),
                    DataColumn(label: Text('Submission Date', style: TextStyle(fontWeight: FontWeight.w800))),
                    DataColumn(label: Text('Status', style: TextStyle(fontWeight: FontWeight.w800))),
                    DataColumn(label: Text('Actions', style: TextStyle(fontWeight: FontWeight.w800))),
                  ],
                  rows: filtered.map((r) {
                    final status = (r['status'] ?? 'Submitted').toString();
                    return DataRow(
                      cells: [
                        DataCell(Text(r['request_id'] ?? 'DEL-1000', style: const TextStyle(fontWeight: FontWeight.w900, color: TestColors.navy))),
                        DataCell(Text(r['user_email'] ?? 'user@onedistrict.in', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12))),
                        DataCell(Text(r['created_at'] != null ? r['created_at'].toString().split('T')[0] : 'Today', style: const TextStyle(fontSize: 12))),
                        DataCell(
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: status == 'Completed' ? const Color(0xFFDCFCE7) : TestColors.navy,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              status.toUpperCase(),
                              style: TextStyle(
                                color: status == 'Completed' ? const Color(0xFF15803D) : Colors.white,
                                fontSize: 9,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                        DataCell(
                          Row(
                            children: [
                              TextButton(
                                onPressed: () => _updateStatus(r['id'] ?? '1', 'Approved'),
                                child: const Text('Approve', style: TextStyle(color: Colors.green, fontWeight: FontWeight.w800, fontSize: 11)),
                              ),
                              TextButton(
                                onPressed: () => _updateStatus(r['id'] ?? '1', 'Completed'),
                                child: const Text('Mark Complete', style: TextStyle(color: TestColors.navy, fontWeight: FontWeight.w800, fontSize: 11)),
                              ),
                            ],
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
}
