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
    final matTitleCtrl = TextEditingController(text: 'Copper Wire & Modular Switch');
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
              const Text('Material Title & Estimated Price (₹):', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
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

                    _store.submitQuotation(booking.id, quotation);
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

  void _showMaterialEstimateDialog(BuildContext context, TestBookingItem booking) {
    final itemCtrl = TextEditingController(text: 'Anchor 16A Switch & Metal Box');
    final costCtrl = TextEditingController(text: '350');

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
              const Text('Submit Material Estimate', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: TestColors.black)),
              const SizedBox(height: 12),
              TextField(
                controller: itemCtrl,
                decoration: const InputDecoration(labelText: 'Material Item Name'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: costCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Estimated Cost (₹)'),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    final item = TestBookingMaterialItem(
                      id: 'MAT-${DateTime.now().millisecondsSinceEpoch}',
                      bookingId: booking.id,
                      itemName: itemCtrl.text,
                      estimatedCost: double.tryParse(costCtrl.text) ?? 350.0,
                    );
                    _store.submitMaterialEstimate(booking.id, [item]);
                    Navigator.pop(ctx);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Material estimate submitted for customer approval!')),
                    );
                  },
                  style: ElevatedButton.styleFrom(backgroundColor: TestColors.navy),
                  child: const Text('Submit Estimate'),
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
            .where((b) => b.status.toLowerCase() != 'completed' && b.status.toLowerCase() != 'cancelled')
            .toList();
        final completedJobs = _store.bookings
            .where((b) => b.status.toLowerCase() == 'completed' || b.status.toLowerCase() == 'cancelled')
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
                  'Ramesh Kumar • Certified Electrician Partner',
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
                          final cleanStatus = job.status.toLowerCase();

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
                                            'ID: ${job.id.length > 8 ? job.id.substring(0, 8) : job.id} • ${job.categoryName}',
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
                                        job.status.replaceAll('_', ' ').toUpperCase(),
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

                                // Operational Partner Actions
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    if (cleanStatus == 'electrician_assigned' || cleanStatus == 'approved') ...[
                                      ElevatedButton.icon(
                                        onPressed: () => _store.updateBookingStatus(job.id, 'on_the_way'),
                                        icon: const Icon(Icons.directions_car_rounded, size: 14),
                                        label: const Text('On The Way', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
                                        style: ElevatedButton.styleFrom(backgroundColor: TestColors.navy, foregroundColor: Colors.white),
                                      ),
                                    ],
                                    if (cleanStatus == 'on_the_way') ...[
                                      ElevatedButton.icon(
                                        onPressed: () => _store.updateBookingStatus(job.id, 'inspection_in_progress'),
                                        icon: const Icon(Icons.search_rounded, size: 14),
                                        label: const Text('Start Inspection', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
                                        style: ElevatedButton.styleFrom(backgroundColor: TestColors.navy, foregroundColor: Colors.white),
                                      ),
                                    ],
                                    if (cleanStatus == 'inspection_in_progress') ...[
                                      ElevatedButton.icon(
                                        onPressed: () => _showQuotationCreatorDialog(context, job),
                                        icon: const Icon(Icons.request_quote_rounded, size: 14),
                                        label: const Text('Submit Quotation', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
                                        style: ElevatedButton.styleFrom(backgroundColor: TestColors.navy, foregroundColor: Colors.white),
                                      ),
                                      ElevatedButton.icon(
                                        onPressed: () => _showMaterialEstimateDialog(context, job),
                                        icon: const Icon(Icons.inventory_2_rounded, size: 14),
                                        label: const Text('Material Estimate', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
                                        style: ElevatedButton.styleFrom(backgroundColor: TestColors.black, foregroundColor: Colors.white),
                                      ),
                                    ],
                                    if (cleanStatus == 'work_confirmed' || cleanStatus == 'in_progress') ...[
                                      ElevatedButton.icon(
                                        onPressed: () => _store.updateBookingStatus(job.id, 'completed'),
                                        icon: const Icon(Icons.check_circle_rounded, size: 14),
                                        label: const Text('Mark Completed', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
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
