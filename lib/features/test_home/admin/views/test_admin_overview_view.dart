import 'package:flutter/material.dart';
import 'package:onedistrict/features/test_home/data/test_home_store.dart';
import 'package:onedistrict/features/test_home/theme/test_home_theme.dart';

class TestAdminOverviewView extends StatelessWidget {
  const TestAdminOverviewView({super.key});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: TestHomeStore.instance,
      builder: (context, _) {
        final store = TestHomeStore.instance;
        final bookings = store.bookings;
        final activeCategories = store.categories.where((c) => c.isEnabled).length;
        final totalCategories = store.categories.where((c) => c.name != 'Cooking Assistance' && c.name != 'Pest Control' && c.name != 'Household Help').length;
        final totalPartners = store.professionals.length;

        double totalRevenue = 0.0;
        final Map<String, double> categoryRevenueMap = {};

        for (final b in bookings) {
          totalRevenue += b.price;
          categoryRevenueMap[b.categoryName] =
              (categoryRevenueMap[b.categoryName] ?? 0.0) + b.price;
        }

        final categoryEntries = categoryRevenueMap.entries.toList();

        final totalRequests = bookings.length;
        final pendingActions = bookings.where((b) => b.status == 'awaiting_approval').length;
        final inProgressJobs = bookings.where((b) => b.status == 'in_progress').length;
        final quotesCount = bookings.where((b) => b.quotation != null || b.status == 'quotation_submitted').length;
        final completedCount = bookings.where((b) => b.status == 'completed' || b.status == 'Closed').length;
        final cancelledCount = bookings.where((b) => b.status == 'cancelled' || b.status == 'rejected').length;

        final cancellationRate = totalRequests > 0
            ? ((cancelledCount / totalRequests) * 100).toStringAsFixed(1)
            : '0.0';

        return ListView(
          padding: const EdgeInsets.all(24),
          children: [
            // Top Section Header
            Row(
              children: [
                const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Operations & Business Intelligence Dashboard',
                      style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: TestColors.black),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Live operational metrics, booking performance, and financial analytics for OneDistrict',
                      style: TextStyle(fontSize: 12, color: TestColors.textMuted),
                    ),
                  ],
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: TestColors.navy.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Row(
                    children: [
                      CircleAvatar(radius: 4, backgroundColor: Colors.green),
                      SizedBox(width: 8),
                      Text(
                        'Live Production Database',
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: TestColors.navy),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),

            // 8 Core Business Overview KPI Cards Grid
            GridView(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 240,
                mainAxisSpacing: 14,
                crossAxisSpacing: 14,
                childAspectRatio: 1.5,
              ),
              children: [
                _kpiCard('Total Paid Bookings', '$totalRequests', Icons.receipt_long_rounded, 'Verified customer bookings'),
                _kpiCard('Total Revenue', '₹${totalRevenue.toStringAsFixed(0)}', Icons.payments_rounded, 'Total collected from bookings'),
                _kpiCard('Active Categories', '$activeCategories / $totalCategories', Icons.category_rounded, 'Enabled customer categories'),
                _kpiCard('Verified Professionals', '$totalPartners', Icons.badge_rounded, 'Registered service partners'),
                _kpiCard('Jobs In Progress', '$inProgressJobs', Icons.sync_rounded, 'Active partner jobs'),
                _kpiCard('Quotations Review', '$quotesCount', Icons.request_quote_rounded, 'Technician estimates'),
                _kpiCard('Pending Admin Actions', '$pendingActions', Icons.hourglass_top_rounded, 'Awaiting admin approval'),
                _kpiCard('Cancellation Rate', '$cancellationRate%', Icons.cancel_outlined, 'Cancelled or rejected %'),
              ],
            ),
            const SizedBox(height: 28),

            // Revenue & Category Funnel Split
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Category Revenue Breakdown
                Expanded(
                  flex: 3,
                  child: Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: TestColors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: TestColors.cardBorder),
                      boxShadow: TestDecorations.cardShadow,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Revenue & Service Demand Distribution',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: TestColors.black),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Breakdown of revenue earned across individual service categories',
                          style: TextStyle(fontSize: 11, color: TestColors.textMuted),
                        ),
                        const SizedBox(height: 16),
                        if (categoryEntries.isEmpty)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 24),
                            child: Center(
                              child: Text(
                                'No paid booking revenue recorded yet in database.',
                                style: TextStyle(fontSize: 12, color: TestColors.textMuted),
                              ),
                            ),
                          )
                        else
                          ...categoryEntries.map((e) {
                            final pct = totalRevenue > 0 ? (e.value / totalRevenue) : 0.0;
                            return _progressRow(e.key, pct, '₹${e.value.toStringAsFixed(0)}');
                          }),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 16),

                // Conversion Funnel
                Expanded(
                  flex: 2,
                  child: Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: TestColors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: TestColors.cardBorder),
                      boxShadow: TestDecorations.cardShadow,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Booking Conversion Funnel',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: TestColors.black),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Lifecycle progression from booking request to completion',
                          style: TextStyle(fontSize: 11, color: TestColors.textMuted),
                        ),
                        const SizedBox(height: 16),
                        _funnelStep('1. Customer Booking Requests', '$totalRequests Bookings'),
                        _funnelStep('2. Technician Inspections/Quotes', '$quotesCount Submitted'),
                        _funnelStep('3. Work In Progress', '$inProgressJobs Active'),
                        _funnelStep('4. Work Completed & Closed', '$completedCount Jobs'),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 28),

            // Recent System Activity Table
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: TestColors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: TestColors.cardBorder),
                boxShadow: TestDecorations.cardShadow,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Recent Operations Audit Log',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: TestColors.black),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Audit trail recording administrative actions, price edits, and partner assignments',
                    style: TextStyle(fontSize: 11, color: TestColors.textMuted),
                  ),
                  const SizedBox(height: 14),
                  if (store.activityLogs.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 20),
                      child: Center(
                        child: Text(
                          'No audit log entries recorded yet.',
                          style: TextStyle(fontSize: 12, color: TestColors.textMuted),
                        ),
                      ),
                    )
                  else
                    Table(
                      border: TableBorder.all(color: TestColors.divider, width: 1),
                      columnWidths: const {
                        0: FixedColumnWidth(100),
                        1: FixedColumnWidth(140),
                        2: FixedColumnWidth(180),
                        3: FlexColumnWidth(),
                      },
                      children: [
                        TableRow(
                          decoration: const BoxDecoration(color: TestColors.background),
                          children: [
                            _tableHeader('Log ID'),
                            _tableHeader('Admin User'),
                            _tableHeader('Action'),
                            _tableHeader('Details'),
                          ],
                        ),
                        ...store.activityLogs.take(5).map(
                              (log) => TableRow(
                                children: [
                                  _tableCell(log.id),
                                  _tableCell(log.adminUser),
                                  _tableCell(log.action),
                                  _tableCell(log.details),
                                ],
                              ),
                            ),
                      ],
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _kpiCard(String title, String value, IconData icon, String tooltip) {
    return Tooltip(
      message: tooltip,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: TestColors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: TestColors.cardBorder),
          boxShadow: TestDecorations.cardShadow,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(child: Text(title, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: TestColors.textMuted), maxLines: 1, overflow: TextOverflow.ellipsis)),
                Icon(icon, color: TestColors.navy, size: 20),
              ],
            ),
            Text(value, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: TestColors.navy)),
          ],
        ),
      ),
    );
  }

  Widget _progressRow(String title, double pct, String val) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(title, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: TestColors.black)),
              Text(val, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: TestColors.navy)),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(value: pct.clamp(0.0, 1.0), backgroundColor: TestColors.divider, color: TestColors.navy, minHeight: 6),
          ),
        ],
      ),
    );
  }

  Widget _funnelStep(String title, String stat) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(title, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: TestColors.black)),
          Text(stat, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: TestColors.navy)),
        ],
      ),
    );
  }

  Widget _tableHeader(String txt) => Padding(padding: const EdgeInsets.all(10), child: Text(txt, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: TestColors.black)));
  Widget _tableCell(String txt) => Padding(padding: const EdgeInsets.all(10), child: Text(txt, style: const TextStyle(fontSize: 11, color: TestColors.black)));
}
