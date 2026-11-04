import 'package:flutter/material.dart';
import 'package:onedistrict/features/test_home/admin/views/admin_booking_details_drawer.dart';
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
    'Awaiting Approval',
    'Approved',
    'Rejected',
    'Electrician Assigned',
    'On The Way',
    'In Progress',
    'Quotation Submitted',
    'Completed',
    'Cancelled',
  ];

  void _openDetails(BuildContext context, String bookingId) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => AdminBookingDetailsDrawer(bookingId: bookingId),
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
                  'Centralized Service Operations & Multi-Category Bookings',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: TestColors.black),
                ),
                SizedBox(height: 4),
                Text(
                  'Manage incoming bookings across all 16 categories, assign partners, and track status lifecycle',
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
                      hintText: 'Search by Booking ID, Customer Name, Phone, Service or Category...',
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
                              child: Text(b.status.replaceAll('_', ' ').toUpperCase(), style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w800)),
                            ),
                          ),
                          DataCell(Text(b.assignedProfessional?.name ?? 'Unassigned', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600))),
                          DataCell(
                            IconButton(
                              icon: const Icon(Icons.tune_rounded, color: TestColors.navy, size: 20),
                              onPressed: () => _openDetails(context, b.id),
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
