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
  String _selectedCategoryFilter = 'All';
  String _selectedStatusFilter = 'All';
  String _selectedPaymentFilter = 'All';
  String _searchQuery = '';

  final List<String> _statusOptions = [
    'All',
    'awaiting_approval',
    'approved',
    'professional_assigned',
    'in_progress',
    'completed',
    'cancelled',
    'rejected',
  ];

  final List<String> _paymentOptions = [
    'All',
    'verified',
    'pending',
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
        final allBookings = _store.bookings;
        final totalRevenue = allBookings
            .where((b) => b.paymentStatus == 'verified')
            .fold(0.0, (sum, b) => sum + b.price);
        final pendingAssignment = allBookings
            .where((b) => b.assignedProfessional == null && b.status != 'cancelled' && b.status != 'rejected')
            .length;
        final completedCount = allBookings.where((b) => b.status == 'completed' || b.status == 'Closed').length;

        final categoriesList = ['All', ..._store.categories.map((c) => c.name)];

        final filteredBookings = allBookings.where((b) {
          final matchesCategory = _selectedCategoryFilter == 'All' ||
              b.categoryName.toLowerCase() == _selectedCategoryFilter.toLowerCase();
          final matchesStatus = _selectedStatusFilter == 'All' ||
              b.status.toLowerCase() == _selectedStatusFilter.toLowerCase();
          final matchesPayment = _selectedPaymentFilter == 'All' ||
              b.paymentStatus.toLowerCase() == _selectedPaymentFilter.toLowerCase();
          final matchesSearch = _searchQuery.isEmpty ||
              b.id.toLowerCase().contains(_searchQuery.toLowerCase()) ||
              b.serviceName.toLowerCase().contains(_searchQuery.toLowerCase()) ||
              b.categoryName.toLowerCase().contains(_searchQuery.toLowerCase()) ||
              b.address.toLowerCase().contains(_searchQuery.toLowerCase());

          return matchesCategory && matchesStatus && matchesPayment && matchesSearch;
        }).toList();

        return ListView(
          padding: const EdgeInsets.all(24),
          children: [
            // Top Header
            const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Centralized Paid Booking Management',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: TestColors.black),
                ),
                SizedBox(height: 4),
                Text(
                  'Centralized operations table for payment-verified bookings across all service categories',
                  style: TextStyle(fontSize: 12, color: TestColors.textMuted),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // Top KPI Summary Cards
            Row(
              children: [
                _buildKpiCard('Total Bookings', '${allBookings.length}', Icons.receipt_long_rounded, TestColors.navy),
                const SizedBox(width: 12),
                _buildKpiCard('Verified Revenue', '₹${totalRevenue.toStringAsFixed(0)}', Icons.payments_rounded, const Color(0xFF16A34A)),
                const SizedBox(width: 12),
                _buildKpiCard('Pending Assignment', '$pendingAssignment', Icons.person_add_rounded, const Color(0xFFD97706)),
                const SizedBox(width: 12),
                _buildKpiCard('Completed Jobs', '$completedCount', Icons.check_circle_rounded, const Color(0xFF2563EB)),
              ],
            ),
            const SizedBox(height: 20),

            // Search & Filter Bar
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: TestColors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: TestColors.cardBorder),
              ),
              child: Column(
                children: [
                  TextField(
                    onChanged: (val) => setState(() => _searchQuery = val),
                    decoration: InputDecoration(
                      hintText: 'Search by Booking ID, Customer, Phone, Service, Category, Address...',
                      prefixIcon: const Icon(Icons.search, color: TestColors.navy),
                      filled: true,
                      fillColor: TestColors.background,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      // Category Filter Dropdown
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          value: _selectedCategoryFilter,
                          decoration: InputDecoration(
                            labelText: 'Category',
                            filled: true,
                            fillColor: TestColors.background,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                          ),
                          items: categoriesList.map((c) => DropdownMenuItem(value: c, child: Text(c, style: const TextStyle(fontSize: 12)))).toList(),
                          onChanged: (val) {
                            if (val != null) setState(() => _selectedCategoryFilter = val);
                          },
                        ),
                      ),
                      const SizedBox(width: 12),

                      // Status Filter Dropdown
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          value: _selectedStatusFilter,
                          decoration: InputDecoration(
                            labelText: 'Booking Status',
                            filled: true,
                            fillColor: TestColors.background,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                          ),
                          items: _statusOptions.map((s) => DropdownMenuItem(value: s, child: Text(s.replaceAll('_', ' ').toUpperCase(), style: const TextStyle(fontSize: 12)))).toList(),
                          onChanged: (val) {
                            if (val != null) setState(() => _selectedStatusFilter = val);
                          },
                        ),
                      ),
                      const SizedBox(width: 12),

                      // Payment Status Dropdown
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          value: _selectedPaymentFilter,
                          decoration: InputDecoration(
                            labelText: 'Payment Gateway Status',
                            filled: true,
                            fillColor: TestColors.background,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                          ),
                          items: _paymentOptions.map((p) => DropdownMenuItem(value: p, child: Text(p.toUpperCase(), style: const TextStyle(fontSize: 12)))).toList(),
                          onChanged: (val) {
                            if (val != null) setState(() => _selectedPaymentFilter = val);
                          },
                        ),
                      ),
                    ],
                  ),
                ],
              ),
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
                      DataColumn(label: Text('Customer', style: TextStyle(fontWeight: FontWeight.w800))),
                      DataColumn(label: Text('Phone', style: TextStyle(fontWeight: FontWeight.w800))),
                      DataColumn(label: Text('Category', style: TextStyle(fontWeight: FontWeight.w800))),
                      DataColumn(label: Text('Selected Service', style: TextStyle(fontWeight: FontWeight.w800))),
                      DataColumn(label: Text('Schedule', style: TextStyle(fontWeight: FontWeight.w800))),
                      DataColumn(label: Text('Amount', style: TextStyle(fontWeight: FontWeight.w800))),
                      DataColumn(label: Text('Payment', style: TextStyle(fontWeight: FontWeight.w800))),
                      DataColumn(label: Text('Booking Status', style: TextStyle(fontWeight: FontWeight.w800))),
                      DataColumn(label: Text('Partner', style: TextStyle(fontWeight: FontWeight.w800))),
                      DataColumn(label: Text('Action', style: TextStyle(fontWeight: FontWeight.w800))),
                    ],
                    rows: filteredBookings.map((b) {
                      final isVerified = b.paymentStatus == 'verified';

                      return DataRow(
                        cells: [
                          DataCell(Text(b.id, style: const TextStyle(fontWeight: FontWeight.w900, color: TestColors.navy))),
                          DataCell(const Text('Customer User', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12))),
                          DataCell(const Text('+91 98765 43210', style: TextStyle(fontSize: 12))),
                          DataCell(Text(b.categoryName, style: const TextStyle(fontSize: 12, color: TestColors.textMuted))),
                          DataCell(Text(b.serviceName, style: const TextStyle(fontWeight: FontWeight.w700, color: TestColors.black))),
                          DataCell(Text(b.timeSlot, style: const TextStyle(fontSize: 11))),
                          DataCell(Text('₹${b.price.toStringAsFixed(0)}', style: const TextStyle(fontWeight: FontWeight.w900, color: TestColors.navy))),
                          DataCell(
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: isVerified ? const Color(0xFFDCFCE7) : const Color(0xFFFEF3C7),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                isVerified ? 'VERIFIED' : 'PENDING',
                                style: TextStyle(
                                  color: isVerified ? const Color(0xFF15803D) : const Color(0xFFB45309),
                                  fontSize: 9,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                          DataCell(
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(color: TestColors.navy, borderRadius: BorderRadius.circular(6)),
                              child: Text(b.status.replaceAll('_', ' ').toUpperCase(), style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w800)),
                            ),
                          ),
                          DataCell(Text(b.assignedProfessional?.name ?? 'Unassigned', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: b.assignedProfessional != null ? TestColors.navy : Colors.red))),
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

  Widget _buildKpiCard(String title, String val, IconData icon, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: TestColors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: TestColors.cardBorder),
          boxShadow: TestDecorations.cardShadow,
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12)),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontSize: 11, color: TestColors.textMuted)),
                  const SizedBox(height: 2),
                  Text(val, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: color)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
