import 'package:flutter/material.dart';
import 'package:onedistrict/features/test_home/data/test_home_store.dart';
import 'package:onedistrict/features/test_home/models/test_service_models.dart';
import 'package:onedistrict/features/test_home/theme/test_home_theme.dart';

class TestBookingDetailsScreen extends StatefulWidget {
  final String bookingId;

  const TestBookingDetailsScreen({super.key, required this.bookingId});

  @override
  State<TestBookingDetailsScreen> createState() => _TestBookingDetailsScreenState();
}

class _TestBookingDetailsScreenState extends State<TestBookingDetailsScreen> {
  final _store = TestHomeStore.instance;

  final List<Map<String, String>> _statusSteps = [
    {'code': 'awaiting_approval', 'label': 'Awaiting Approval'},
    {'code': 'approved', 'label': 'Approved'},
    {'code': 'electrician_assigned', 'label': 'Electrician Assigned'},
    {'code': 'on_the_way', 'label': 'On The Way'},
    {'code': 'inspection_in_progress', 'label': 'Inspection in Progress'},
    {'code': 'quotation_submitted', 'label': 'Quotation Submitted'},
    {'code': 'work_confirmed', 'label': 'Work Confirmed'},
    {'code': 'in_progress', 'label': 'In Progress'},
    {'code': 'completed', 'label': 'Completed'},
  ];

  int _getStepIndex(String status) {
    final cleanStatus = status.toLowerCase();
    for (int i = 0; i < _statusSteps.length; i++) {
      if (_statusSteps[i]['code'] == cleanStatus) return i;
    }
    if (cleanStatus == 'booking requested' || cleanStatus == 'pending') return 0;
    if (cleanStatus == 'professional assigned') return 2;
    if (cleanStatus == 'completed') return _statusSteps.length - 1;
    return 1;
  }

  void _showRatingDialog(BuildContext context, TestBookingItem booking) {
    int rating = 5;
    final textController = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text(
            'Rate Service',
            style: TextStyle(fontWeight: FontWeight.w900, color: TestColors.navy),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('How was your experience with the electrician?', style: TextStyle(fontSize: 12.5, color: TestColors.textMuted)),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(5, (index) {
                  final starVal = index + 1;
                  return IconButton(
                    icon: Icon(
                      starVal <= rating ? Icons.star_rounded : Icons.star_border_rounded,
                      color: const Color(0xFFF59E0B),
                      size: 32,
                    ),
                    onPressed: () {
                      setDialogState(() => rating = starVal);
                    },
                  );
                }),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: textController,
                maxLines: 2,
                decoration: InputDecoration(
                  hintText: 'Write feedback (optional)...',
                  hintStyle: const TextStyle(fontSize: 12, color: TestColors.textMuted),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                await _store.submitReview(booking.id, rating, textController.text.trim());
                if (ctx.mounted) Navigator.pop(ctx);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Thank you for rating your service!')),
                  );
                }
              },
              style: ElevatedButton.styleFrom(backgroundColor: TestColors.navy),
              child: const Text('Submit Rating'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _store,
      builder: (context, _) {
        final booking = _store.getBookingById(widget.bookingId) ??
            TestBookingItem(
              id: widget.bookingId,
              serviceName: 'Electrician Inspection Visit',
              categoryName: 'Electrician',
              imageUrl: '',
              bookingDate: DateTime.now(),
              timeSlot: '10:00 AM - 12:00 PM',
              address: 'Civil Lines, Central District',
              price: 99.0,
              status: 'awaiting_approval',
            );

        final currentStepIdx = _getStepIndex(booking.status);
        final pro = booking.assignedProfessional;

        return Scaffold(
          backgroundColor: TestColors.background,
          appBar: AppBar(
            backgroundColor: TestColors.navy,
            foregroundColor: Colors.white,
            elevation: 0,
            title: Text(
              'Booking #${booking.id.length > 8 ? booking.id.substring(0, 8) : booking.id}',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Colors.white),
            ),
          ),
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header Status Card
                Container(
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
                            decoration: BoxDecoration(color: TestColors.navy.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10)),
                            child: const Icon(Icons.flash_on_rounded, color: TestColors.navy, size: 22),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(booking.serviceName, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: TestColors.black)),
                                Text('Category: ${booking.categoryName}', style: const TextStyle(fontSize: 11, color: TestColors.textMuted)),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(color: TestColors.navy, borderRadius: BorderRadius.circular(8)),
                            child: Text(
                              booking.status.replaceAll('_', ' ').toUpperCase(),
                              style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // 10-Status Timeline Tracker
                const Text('Live Booking Timeline', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: TestColors.black)),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: TestColors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: TestColors.cardBorder),
                  ),
                  child: Column(
                    children: List.generate(_statusSteps.length, (index) {
                      final step = _statusSteps[index];
                      final isCompleted = index <= currentStepIdx;
                      final isCurrent = index == currentStepIdx;

                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Column(
                            children: [
                              Container(
                                width: 22,
                                height: 22,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: isCompleted ? TestColors.navy : TestColors.background,
                                  border: Border.all(
                                    color: isCompleted ? TestColors.navy : TestColors.cardBorder,
                                    width: 2,
                                  ),
                                ),
                                child: isCompleted
                                    ? const Icon(Icons.check, size: 14, color: Colors.white)
                                    : null,
                              ),
                              if (index < _statusSteps.length - 1)
                                Container(
                                  width: 2,
                                  height: 28,
                                  color: index < currentStepIdx ? TestColors.navy : TestColors.cardBorder,
                                ),
                            ],
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.only(top: 2, bottom: 12),
                              child: Text(
                                step['label']!,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: isCurrent ? FontWeight.w900 : (isCompleted ? FontWeight.w700 : FontWeight.w500),
                                  color: isCompleted ? TestColors.black : TestColors.textMuted,
                                ),
                              ),
                            ),
                          ),
                        ],
                      );
                    }),
                  ),
                ),
                const SizedBox(height: 20),

                // Assigned Electrician Section
                if (pro != null) ...[
                  const Text('Assigned Electrician', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: TestColors.black)),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: TestColors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: TestColors.cardBorder),
                    ),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 24,
                          backgroundColor: TestColors.navy,
                          child: Text(pro.name[0], style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18)),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(pro.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: TestColors.black)),
                              Text(pro.specialization, style: const TextStyle(fontSize: 11, color: TestColors.textMuted)),
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  const Icon(Icons.star_rounded, color: Color(0xFFF59E0B), size: 16),
                                  Text(' ${pro.rating} (${pro.completedJobs} jobs)', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                                ],
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.phone_rounded, color: TestColors.navy),
                          onPressed: () {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Calling electrician at ${pro.phone}')),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                ],

                // Quotation Sheet (if submitted)
                if (booking.quotation != null) ...[
                  const Text('Service Quotation', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: TestColors.black)),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: TestColors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: TestColors.navy.withValues(alpha: 0.3), width: 1.5),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('Quotation #${booking.quotation!.quotationId}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(color: TestColors.navy, borderRadius: BorderRadius.circular(6)),
                              child: Text(booking.quotation!.status.toUpperCase(), style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold)),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text('Problem: ${booking.quotation!.problemIdentified}', style: const TextStyle(fontSize: 12, color: TestColors.textMuted)),
                        const Divider(height: 16),
                        ...booking.quotation!.items.map((item) => Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(item.title, style: const TextStyle(fontSize: 12)),
                              Text('₹${item.cost.toStringAsFixed(0)}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                            ],
                          ),
                        )),
                        const Divider(height: 16),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Grand Total', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15, color: TestColors.black)),
                            Text('₹${booking.quotation!.totalAmount.toStringAsFixed(0)}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18, color: TestColors.navy)),
                          ],
                        ),
                        if (booking.quotation!.status == 'Pending Approval') ...[
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: () => _store.respondToQuotation(booking.id, booking.quotation!.quotationId, 'rejected'),
                                  style: OutlinedButton.styleFrom(foregroundColor: Colors.red),
                                  child: const Text('Reject'),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: ElevatedButton(
                                  onPressed: () => _store.respondToQuotation(booking.id, booking.quotation!.quotationId, 'approved'),
                                  style: ElevatedButton.styleFrom(backgroundColor: TestColors.navy),
                                  child: const Text('Approve Work'),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                ],

                // Material Estimates (if any submitted)
                if (booking.materials.isNotEmpty) ...[
                  const Text('Material Estimate & Procurement', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: TestColors.black)),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: TestColors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: TestColors.cardBorder),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: booking.materials.map((m) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('${m.itemName} (${m.quantity}x)', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
                                Text('Estimated: ₹${m.estimatedCost.toStringAsFixed(0)}', style: const TextStyle(fontSize: 11, color: TestColors.textMuted)),
                              ],
                            ),
                            if (m.status == 'pending')
                              Row(
                                children: [
                                  IconButton(
                                    icon: const Icon(Icons.close, color: Colors.red, size: 20),
                                    onPressed: () => _store.respondToMaterialEstimate(booking.id, m.id, 'rejected'),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.check, color: Colors.green, size: 20),
                                    onPressed: () => _store.respondToMaterialEstimate(booking.id, m.id, 'approved'),
                                  ),
                                ],
                              )
                            else
                              Text(m.status.toUpperCase(), style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: m.status == 'approved' ? Colors.green : Colors.red)),
                          ],
                        ),
                      )).toList(),
                    ),
                  ),
                  const SizedBox(height: 20),
                ],

                // Rating & Feedback Card (if completed)
                if (booking.status.toLowerCase() == 'completed') ...[
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: TestColors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: TestColors.cardBorder),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Service Completed', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: TestColors.black)),
                            Text(booking.review != null ? 'Rating: ${booking.review!.rating} ★' : 'Rate your electrician experience', style: const TextStyle(fontSize: 11, color: TestColors.textMuted)),
                          ],
                        ),
                        ElevatedButton(
                          onPressed: () => _showRatingDialog(context, booking),
                          style: ElevatedButton.styleFrom(backgroundColor: TestColors.navy),
                          child: Text(booking.review != null ? 'Edit Rating' : 'Rate Service'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                ],

                // Address & Details Card
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: TestColors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: TestColors.cardBorder),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Booking Summary', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: TestColors.black)),
                      const Divider(height: 16),
                      Text('Address: ${booking.address}', style: const TextStyle(fontSize: 12, color: TestColors.textMuted)),
                      const SizedBox(height: 4),
                      Text('Schedule Slot: ${booking.timeSlot}', style: const TextStyle(fontSize: 12, color: TestColors.textMuted)),
                      const SizedBox(height: 4),
                      Text('Material Preference: ${booking.procurementChoice == "customer_provided" ? "Customer Provided" : "Electrician Arranged"}', style: const TextStyle(fontSize: 12, color: TestColors.textMuted)),
                      const SizedBox(height: 4),
                      Text('Inspection Fee Payment: ${booking.paymentStatus.toUpperCase()}', style: const TextStyle(fontSize: 12, color: TestColors.navy, fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),
        );
      },
    );
  }
}
