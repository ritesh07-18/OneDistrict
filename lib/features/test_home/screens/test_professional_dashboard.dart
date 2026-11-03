import 'package:flutter/material.dart';
import 'package:onedistrict/features/test_home/data/test_home_store.dart';
import 'package:onedistrict/features/test_home/models/test_service_models.dart';
import 'package:onedistrict/features/test_home/theme/test_home_theme.dart';

class TestProfessionalDashboard extends StatefulWidget {
  const TestProfessionalDashboard({super.key});

  @override
  State<TestProfessionalDashboard> createState() =>
      _TestProfessionalDashboardState();
}

class _TestProfessionalDashboardState
    extends State<TestProfessionalDashboard> {
  int _selectedTab = 0; // 0 = Active Jobs, 1 = Completed Jobs
  final _store = TestHomeStore.instance;

  void _showQuotationCreatorDialog(BuildContext context, TestBookingItem booking) {
    final problemCtrl = TextEditingController(text: 'Faulty internal wiring and damaged terminal breaker');
    final matTitleCtrl = TextEditingController(text: 'Copper Wire & Modular Switch Break');
    final matCostCtrl = TextEditingController(text: '550');
    final labourCostCtrl = TextEditingController(text: '299');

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
                  const Icon(Icons.request_quote_rounded, color: TestColors.navy, size: 24),
                  const SizedBox(width: 10),
                  Text(
                    'Prepare Quotation for ${booking.id}',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: TestColors.black),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              const Divider(height: 20),
              const Text('Diagnosed Problem:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              TextField(
                controller: problemCtrl,
                decoration: InputDecoration(
                  filled: true,
                  fillColor: TestColors.background,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                  contentPadding: const EdgeInsets.all(12),
                ),
              ),
              const SizedBox(height: 14),
              const Text('Material Title & Price (₹):', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: TextField(
                      controller: matTitleCtrl,
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: TestColors.background,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                        contentPadding: const EdgeInsets.all(12),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: matCostCtrl,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: TestColors.background,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                        contentPadding: const EdgeInsets.all(12),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              const Text('Labor Charge (₹):', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              TextField(
                controller: labourCostCtrl,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  filled: true,
                  fillColor: TestColors.background,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                  contentPadding: const EdgeInsets.all(12),
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: () {
                    final matCost = double.tryParse(matCostCtrl.text) ?? 550.0;
                    final labourCost = double.tryParse(labourCostCtrl.text) ?? 299.0;
                    final total = matCost + labourCost + 49.0;

                    final quotation = TestQuotation(
                      quotationId: 'QT-${(6000 + (DateTime.now().millisecondsSinceEpoch % 3000))}',
                      bookingId: booking.id,
                      serviceName: booking.serviceName,
                      problemIdentified: problemCtrl.text,
                      items: [
                        TestQuotationItem(title: matTitleCtrl.text, cost: matCost, isMaterial: true),
                        TestQuotationItem(title: 'Labor & Technical Testing', cost: labourCost, isMaterial: false),
                      ],
                      materialCost: matCost,
                      labourCharges: labourCost,
                      additionalCharges: 49.0,
                      totalAmount: total,
                      expectedCompletionTime: '45 mins',
                      status: 'Pending Approval',
                    );

                    _store.attachQuotation(booking.id, quotation);
                    Navigator.pop(ctx);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Quotation submitted to customer for approval!'),
                        backgroundColor: TestColors.navy,
                      ),
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: TestColors.navy,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: const Text('Submit Quotation to Customer', style: TextStyle(fontWeight: FontWeight.w800)),
                ),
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
        final activeJobs = _store.bookings
            .where((b) => b.status != 'Completed' && b.status != 'Closed')
            .toList();
        final completedJobs = _store.bookings
            .where((b) => b.status == 'Completed' || b.status == 'Closed')
            .toList();

        final displayJobs = _selectedTab == 0 ? activeJobs : completedJobs;

        return Scaffold(
          backgroundColor: TestColors.background,
          appBar: AppBar(
            backgroundColor: TestColors.navy,
            foregroundColor: Colors.white,
            elevation: 0,
            title: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'OneDistrict Partner App',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Colors.white),
                ),
                Text(
                  'Ramesh Kumar • Certified Partner',
                  style: TextStyle(fontSize: 11, color: Color(0xFFCBD5E1)),
                ),
              ],
            ),
          ),
          body: Column(
            children: [
              // Active vs Completed Tabs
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
                            color: _selectedTab == 0 ? Colors.white : Colors.white.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            'Assigned Jobs (${activeJobs.length})',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: _selectedTab == 0 ? TestColors.navy : Colors.white,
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
                            color: _selectedTab == 1 ? Colors.white : Colors.white.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            'Completed Jobs (${completedJobs.length})',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: _selectedTab == 1 ? TestColors.navy : Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Jobs List
              Expanded(
                child: displayJobs.isEmpty
                    ? const Center(
                        child: Text(
                          'No jobs available in this view',
                          style: TextStyle(color: TestColors.textMuted),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: displayJobs.length,
                        itemBuilder: (context, index) {
                          final job = displayJobs[index];
                          return Container(
                            margin: const EdgeInsets.only(bottom: 16),
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: TestColors.white,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: TestColors.cardBorder),
                              boxShadow: TestDecorations.cardShadow,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(8),
                                      decoration: BoxDecoration(
                                        color: TestColors.navy.withValues(alpha: 0.1),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: const Icon(Icons.build_circle_rounded, color: TestColors.navy, size: 24),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            job.serviceName,
                                            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: TestColors.black),
                                          ),
                                          Text(
                                            'ID: ${job.id} • ${job.categoryName}',
                                            style: const TextStyle(fontSize: 11, color: TestColors.textMuted),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: TestColors.navy,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        job.status.toUpperCase(),
                                        style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w800),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: TestColors.background,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(Icons.location_on_rounded, color: TestColors.navy, size: 16),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          job.address,
                                          style: const TextStyle(fontSize: 12, color: TestColors.black, fontWeight: FontWeight.w600),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 12),

                                // Operational Action Controls
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    if (job.status == 'Booking Requested' || job.status == 'Professional Assigned') ...[
                                      ElevatedButton.icon(
                                        onPressed: () => _store.updateBookingStatus(job.id, 'Professional On The Way'),
                                        icon: const Icon(Icons.directions_car_rounded, size: 14),
                                        label: const Text('Mark On The Way', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
                                        style: ElevatedButton.styleFrom(backgroundColor: TestColors.navy, foregroundColor: Colors.white),
                                      ),
                                    ],
                                    if (job.status == 'Professional On The Way') ...[
                                      ElevatedButton.icon(
                                        onPressed: () => _store.updateBookingStatus(job.id, 'Professional Arrived'),
                                        icon: const Icon(Icons.pin_drop_rounded, size: 14),
                                        label: const Text('Mark Arrived', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
                                        style: ElevatedButton.styleFrom(backgroundColor: TestColors.navy, foregroundColor: Colors.white),
                                      ),
                                    ],
                                    if (job.status == 'Professional Arrived' || job.status == 'Inspection In Progress') ...[
                                      ElevatedButton.icon(
                                        onPressed: () => _showQuotationCreatorDialog(context, job),
                                        icon: const Icon(Icons.request_quote_rounded, size: 14),
                                        label: const Text('Create Quotation', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
                                        style: ElevatedButton.styleFrom(backgroundColor: TestColors.navy, foregroundColor: Colors.white),
                                      ),
                                    ],
                                    if (job.status == 'Quotation Approved' || job.status == 'Service In Progress') ...[
                                      ElevatedButton.icon(
                                        onPressed: () => _store.updateBookingStatus(job.id, 'Completed'),
                                        icon: const Icon(Icons.check_circle_rounded, size: 14),
                                        label: const Text('Mark Service Completed', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
                                        style: ElevatedButton.styleFrom(backgroundColor: TestColors.navy, foregroundColor: Colors.white),
                                      ),
                                    ],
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
