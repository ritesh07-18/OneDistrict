import 'package:flutter/material.dart';
import 'package:onedistrict/features/test_home/data/test_home_store.dart';
import 'package:onedistrict/features/test_home/models/test_service_models.dart';
import 'package:onedistrict/features/test_home/theme/test_home_theme.dart';
import 'package:onedistrict/features/test_home/widgets/test_quotation_viewer_sheet.dart';

class TestBookingsScreen extends StatefulWidget {
  const TestBookingsScreen({super.key});

  @override
  State<TestBookingsScreen> createState() => _TestBookingsScreenState();
}

class _TestBookingsScreenState extends State<TestBookingsScreen> {
  int _selectedTab = 0; // 0 = Active, 1 = Completed

  static const List<String> _lifecycleStages = [
    'Booking Confirmed',
    'Professional Assigned',
    'On the Way',
    'Arrived',
    'Inspection Completed',
    'Quotation Received',
    'Quotation Approved',
    'Service in Progress',
    'Completed',
    'Payment Completed',
  ];

  int _getStageIndex(String status) {
    final idx = _lifecycleStages.indexOf(status);
    return idx >= 0 ? idx : 0;
  }

  void _approveQuotation(TestBookingItem booking) {
    setState(() {
      if (booking.quotation != null) {
        booking.quotation!.status = 'Approved';
      }
      booking.status = 'Service in Progress';
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Quotation Approved! Technician is starting work.'),
        backgroundColor: TestColors.navy,
        duration: Duration(seconds: 3),
      ),
    );
  }

  void _rejectQuotation(TestBookingItem booking) {
    setState(() {
      if (booking.quotation != null) {
        booking.quotation!.status = 'Rejected';
      }
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Quotation rejected. Support team will contact you.'),
        backgroundColor: TestColors.black,
        duration: Duration(seconds: 3),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: TestHomeStore.instance,
      builder: (context, _) {
        final bookings = TestHomeStore.instance.bookings;
        final activeBookings =
            bookings.where((b) => b.status != 'Completed' && b.status != 'Payment Completed').toList();
        final completedBookings =
            bookings.where((b) => b.status == 'Completed' || b.status == 'Payment Completed').toList();
        final displayList =
            _selectedTab == 0 ? activeBookings : completedBookings;

    return Scaffold(
      backgroundColor: TestColors.background,
      appBar: AppBar(
        backgroundColor: TestColors.navy,
        elevation: 0,
        title: const Text(
          'My Service Bookings',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: Colors.white,
          ),
        ),
      ),
      body: Column(
        children: [
          // Sub Header Tabs
          Container(
            color: TestColors.navy,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            child: Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _selectedTab = 0),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        color: _selectedTab == 0
                            ? Colors.white
                            : Colors.white.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        'Active (${activeBookings.length})',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: _selectedTab == 0
                              ? TestColors.navy
                              : Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _selectedTab = 1),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        color: _selectedTab == 1
                            ? Colors.white
                            : Colors.white.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        'Completed (${completedBookings.length})',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: _selectedTab == 1
                              ? TestColors.navy
                              : Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Bookings List
          Expanded(
            child: displayList.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          _selectedTab == 0
                              ? Icons.calendar_today_rounded
                              : Icons.check_circle_outline_rounded,
                          size: 64,
                          color: TestColors.textMuted,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          _selectedTab == 0
                              ? 'No active service bookings'
                              : 'No completed service bookings yet',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: TestColors.black,
                          ),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: displayList.length,
                    itemBuilder: (context, index) {
                      final item = displayList[index];
                      final currentStageIdx = _getStageIndex(item.status);

                      return Container(
                        margin: const EdgeInsets.only(bottom: 16),
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: TestColors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                              color: TestColors.cardBorder, width: 1),
                          boxShadow: TestDecorations.cardShadow,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Header Row
                            Row(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(10),
                                  child: Image.network(
                                    item.imageUrl,
                                    width: 48,
                                    height: 48,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, _, _) => Container(
                                      width: 48,
                                      height: 48,
                                      color: TestColors.navy.withValues(alpha: 0.1),
                                      child: const Icon(
                                          Icons.build_rounded,
                                          color: TestColors.navy),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        item.serviceName,
                                        style: const TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w800,
                                          color: TestColors.black,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        'ID: ${item.id} • ${item.categoryName}',
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: TestColors.textMuted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: TestColors.navy,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    item.status.toUpperCase(),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 9,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),

                            // Professional Info
                            if (item.assignedProfessional != null) ...[
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: TestColors.background,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(Icons.badge_rounded,
                                        color: TestColors.navy, size: 18),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        'Assigned: ${item.assignedProfessional!.name}',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: TestColors.black,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 12),
                            ],

                            // Pending Quotation Alert Banner
                            if (item.quotation != null &&
                                item.quotation!.status == 'Pending Approval') ...[
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: TestColors.navy.withValues(alpha: 0.08),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: TestColors.navy.withValues(alpha: 0.2),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(Icons.request_quote_rounded,
                                        color: TestColors.navy, size: 22),
                                    const SizedBox(width: 10),
                                    const Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Quotation Ready for Approval',
                                            style: TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w800,
                                              color: TestColors.black,
                                            ),
                                          ),
                                          Text(
                                            'Review materials & labor charges before work begins',
                                            style: TextStyle(
                                              fontSize: 10,
                                              color: TestColors.textMuted,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    ElevatedButton(
                                      onPressed: () {
                                        TestQuotationViewerSheet.show(
                                          context,
                                          booking: item,
                                          onApproved: () =>
                                              _approveQuotation(item),
                                          onRejected: () =>
                                              _rejectQuotation(item),
                                        );
                                      },
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: TestColors.navy,
                                        foregroundColor: Colors.white,
                                        elevation: 0,
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 12, vertical: 6),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                      ),
                                      child: const Text('Review',
                                          style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w800)),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 12),
                            ],

                            // Progress Indicator Bar
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    const Text(
                                      'Booking Progress',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: TestColors.textMuted,
                                      ),
                                    ),
                                    Text(
                                      'Step ${currentStageIdx + 1} of ${_lifecycleStages.length}',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                        color: TestColors.navy,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(4),
                                  child: LinearProgressIndicator(
                                    value: (currentStageIdx + 1) /
                                        _lifecycleStages.length,
                                    backgroundColor: TestColors.divider,
                                    color: TestColors.navy,
                                    minHeight: 6,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            const Divider(height: 1, color: TestColors.divider),
                            const SizedBox(height: 12),

                            // Footer Details
                            Row(
                              children: [
                                const Icon(Icons.schedule_rounded,
                                    size: 16, color: TestColors.navy),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    item.timeSlot,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: TestColors.black,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                Text(
                                  '₹${item.price.toStringAsFixed(0)}',
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w900,
                                    color: TestColors.navy,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
      },
    );
  }
}
