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
        final activePartners = store.professionals.where((p) => p.isAvailable).length;

        double totalRevenue = 0.0;
        for (final b in bookings) {
          totalRevenue += b.price;
        }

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
                      'System Overview & Real-Time Operations',
                      style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: TestColors.black),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Live metrics for OneDistrict test home services business in Balrampur / Central District',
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
                        'Live Test Environment',
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: TestColors.navy),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),

            // KPI Cards Grid
            GridView(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 220,
                mainAxisSpacing: 14,
                crossAxisSpacing: 14,
                childAspectRatio: 1.6,
              ),
              children: [
                _kpiCard('Total Bookings', '${bookings.length}', Icons.receipt_long_rounded),
                _kpiCard('Total Revenue', '₹${totalRevenue.toStringAsFixed(0)}', Icons.payments_rounded),
                _kpiCard('Active Categories', '$activeCategories / 16', Icons.category_rounded),
                _kpiCard('Active Partners', '$activePartners / 3', Icons.badge_rounded),
                _kpiCard('In-Progress Jobs', '${bookings.where((b) => b.status == 'Service In Progress').length}', Icons.sync_rounded),
                _kpiCard('Pending Quotations', '${bookings.where((b) => b.status == 'Quotation Pending').length}', Icons.request_quote_rounded),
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
                        const SizedBox(height: 16),
                        _progressRow('AC & Appliance Repair', 0.45, '₹4,800'),
                        _progressRow('Electrician Services', 0.28, '₹2,950'),
                        _progressRow('Home Cleaning & Pest', 0.18, '₹1,999'),
                        _progressRow('Salon & Beauty at Home', 0.09, '₹998'),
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
                        const SizedBox(height: 16),
                        _funnelStep('1. Category Browse', '100% (240 views)'),
                        _funnelStep('2. Diagnostic / Service Select', '62% (148 requests)'),
                        _funnelStep('3. Inspection & Quotation', '41% (98 quotes)'),
                        _funnelStep('4. Work Completed & Paid', '35% (84 completed)'),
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
                  const SizedBox(height: 14),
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

  Widget _kpiCard(String title, String value, IconData icon) {
    return Container(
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
              Text(title, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: TestColors.textMuted)),
              Icon(icon, color: TestColors.navy, size: 20),
            ],
          ),
          Text(value, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: TestColors.navy)),
        ],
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
            child: LinearProgressIndicator(value: pct, backgroundColor: TestColors.divider, color: TestColors.navy, minHeight: 6),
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
