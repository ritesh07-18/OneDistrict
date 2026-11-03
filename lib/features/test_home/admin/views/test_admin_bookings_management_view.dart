import 'package:flutter/material.dart';
import 'package:onedistrict/features/test_home/data/test_home_store.dart';
import 'package:onedistrict/features/test_home/models/test_service_models.dart';
import 'package:onedistrict/features/test_home/theme/test_home_theme.dart';

class TestAdminBookingsManagementView extends StatefulWidget {
  const TestAdminBookingsManagementView({super.key});

  @override
  State<TestAdminBookingsManagementView> createState() =>
      _TestAdminBookingsManagementViewState();
}

class _TestAdminBookingsManagementViewState
    extends State<TestAdminBookingsManagementView> {
  final _store = TestHomeStore.instance;
  String _selectedStatusFilter = 'All';
  String _searchQuery = '';

  final List<String> _statusOptions = [
    'All',
    'Pending Admin Approval',
    'Approved',
    'Rejected',
    'Worker Assigned',
    'On The Way',
    'In Progress',
    'Completed',
    'Cancelled',
  ];

  void _showBookingDetailsDrawer(BuildContext context, TestBookingItem booking) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          top: 20,
          left: 20,
          right: 20,
          bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    'Booking Details: ${booking.id}',
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: TestColors.navy),
                  ),
                  const Spacer(),
                  IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(ctx)),
                ],
              ),
              const Divider(height: 16),

              // Service & Customer Details
              Text('Service: ${booking.serviceName}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
              Text('Category: ${booking.categoryName} • ${booking.subcategoryName}', style: const TextStyle(color: TestColors.textMuted, fontSize: 12)),
              const SizedBox(height: 10),
              Text('Customer Address: ${booking.address}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
              Text('Scheduled Slot: ${booking.timeSlot}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
              Text('Total Price: ₹${booking.price.toStringAsFixed(0)}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: TestColors.navy)),
              const SizedBox(height: 14),

              // Answers List
              if (booking.answers.isNotEmpty) ...[
                const Text('Customer Preferences / Responses:', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: TestColors.background, borderRadius: BorderRadius.circular(10)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: booking.answers.entries.map((e) => Text('• ${e.key}: ${e.value}', style: const TextStyle(fontSize: 11))).toList(),
                  ),
                ),
                const SizedBox(height: 14),
              ],

              // Admin Action Buttons
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        _store.updateBookingStatus(booking.id, 'rejected', adminUser: 'Founder Admin');
                        Navigator.pop(ctx);
                      },
                      style: OutlinedButton.styleFrom(foregroundColor: Colors.red),
                      child: const Text('Reject Booking'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () {
                        _store.updateBookingStatus(booking.id, 'approved', adminUser: 'Founder Admin');
                        
                        // Automatically assign a mock professional if they don't have one
                        if (booking.assignedProfessional == null && _store.professionals.isNotEmpty) {
                          _store.assignProfessional(booking.id, _store.professionals.first, adminUser: 'Founder Admin');
                        }

                        Navigator.pop(ctx);
                      },
                      style: ElevatedButton.styleFrom(backgroundColor: TestColors.navy),
                      child: const Text('Approve & Assign'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _store,
      builder: (context, _) {
        final filteredBookings = _store.bookings.where((b) {
          final matchesStatus = _selectedStatusFilter == 'All' || b.status.toLowerCase() == _selectedStatusFilter.toLowerCase();
          final matchesSearch = _searchQuery.isEmpty ||
              b.id.toLowerCase().contains(_searchQuery.toLowerCase()) ||
              b.serviceName.toLowerCase().contains(_searchQuery.toLowerCase()) ||
              b.categoryName.toLowerCase().contains(_searchQuery.toLowerCase());
          return matchesStatus && matchesSearch;
        }).toList();

        return ListView(
          padding: const EdgeInsets.all(24),
          children: [
            // Top Header
            const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Simplified 8-Status Booking Operations Management',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: TestColors.black),
                ),
                SizedBox(height: 4),
                Text(
                  'Filter across all booking statuses, inspect answers, reassign partners, and handle cancellations',
                  style: TextStyle(fontSize: 12, color: TestColors.textMuted),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // Search & Status Filters
            Row(
              children: [
                Expanded(
                  child: TextField(
                    onChanged: (val) => setState(() => _searchQuery = val),
                    decoration: InputDecoration(
                      hintText: 'Search by Booking ID, Service, Category...',
                      prefixIcon: const Icon(Icons.search, color: TestColors.navy),
                      filled: true,
                      fillColor: TestColors.white,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: TestColors.cardBorder)),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                DropdownButton<String>(
                  value: _selectedStatusFilter,
                  underline: const SizedBox.shrink(),
                  items: _statusOptions.map((s) => DropdownMenuItem(value: s, child: Text(s))).toList(),
                  onChanged: (val) {
                    if (val != null) setState(() => _selectedStatusFilter = val);
                  },
                ),
              ],
            ),
            const SizedBox(height: 20),

            // Bookings Table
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
                      DataColumn(label: Text('Booking ID', style: TextStyle(fontWeight: FontWeight.w800))),
                      DataColumn(label: Text('Service', style: TextStyle(fontWeight: FontWeight.w800))),
                      DataColumn(label: Text('Category', style: TextStyle(fontWeight: FontWeight.w800))),
                      DataColumn(label: Text('Amount', style: TextStyle(fontWeight: FontWeight.w800))),
                      DataColumn(label: Text('Status', style: TextStyle(fontWeight: FontWeight.w800))),
                      DataColumn(label: Text('Partner', style: TextStyle(fontWeight: FontWeight.w800))),
                      DataColumn(label: Text('Action', style: TextStyle(fontWeight: FontWeight.w800))),
                    ],
                    rows: filteredBookings.map((b) {
                      return DataRow(
                        cells: [
                          DataCell(Text(b.id, style: const TextStyle(fontWeight: FontWeight.w900, color: TestColors.navy))),
                          DataCell(Text(b.serviceName, style: const TextStyle(fontWeight: FontWeight.w700, color: TestColors.black))),
                          DataCell(Text(b.categoryName, style: const TextStyle(fontSize: 12, color: TestColors.textMuted))),
                          DataCell(Text('₹${b.price.toStringAsFixed(0)}', style: const TextStyle(fontWeight: FontWeight.w900, color: TestColors.navy))),
                          DataCell(
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(color: TestColors.navy, borderRadius: BorderRadius.circular(6)),
                              child: Text(b.status.toUpperCase(), style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w800)),
                            ),
                          ),
                          DataCell(Text(b.assignedProfessional?.name ?? 'Unassigned', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600))),
                          DataCell(
                            IconButton(
                              icon: const Icon(Icons.visibility_rounded, color: TestColors.navy, size: 20),
                              onPressed: () => _showBookingDetailsDrawer(context, b),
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
      },
    );
  }
}
