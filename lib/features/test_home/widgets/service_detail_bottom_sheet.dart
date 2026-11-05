import 'package:flutter/material.dart';
import 'package:onedistrict/features/test_home/data/test_home_store.dart';
import 'package:onedistrict/features/test_home/models/test_service_models.dart';
import 'package:onedistrict/features/test_home/theme/test_home_theme.dart';

class ServiceDetailBottomSheet extends StatefulWidget {
  final TestSubService subService;

  const ServiceDetailBottomSheet({super.key, required this.subService});

  static void show(BuildContext context, TestSubService subService) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ServiceDetailBottomSheet(subService: subService),
    );
  }

  @override
  State<ServiceDetailBottomSheet> createState() => _ServiceDetailBottomSheetState();
}

class _ServiceDetailBottomSheetState extends State<ServiceDetailBottomSheet> {
  final _store = TestHomeStore.instance;

  @override
  Widget build(BuildContext context) {
    final sub = widget.subService;

    // Default process steps if empty
    final processSteps = sub.processSteps.isNotEmpty
        ? sub.processSteps
        : const [
            ServiceProcessStep(stepNumber: 1, title: 'Inspection & Setup', description: 'Technician inspects the site and sets up safety equipment.'),
            ServiceProcessStep(stepNumber: 2, title: 'Precision Service Execution', description: 'Performs repair or installation using specialized tools.'),
            ServiceProcessStep(stepNumber: 3, title: 'Quality Check & Clean Up', description: 'Tests functionality and leaves the area completely clean.'),
            ServiceProcessStep(stepNumber: 4, title: 'Service Warranty Activation', description: 'Covered by OneDistrict service warranty guidelines.'),
          ];

    // Default please note items if empty
    final pleaseNotes = sub.pleaseNote.isNotEmpty
        ? sub.pleaseNote
        : const [
            'Labour charges and material costs are separate.',
            'Spare parts can be arranged by customer or electrician.',
            'Please ensure area is cleared for technician access.',
          ];

    return AnimatedBuilder(
      animation: _store,
      builder: (context, _) {
        final qtyInCart = _store.getQuantityInCart(sub.id);

        return Container(
          height: MediaQuery.of(context).size.height * 0.88,
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Top Bar Header & Close Button
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      sub.name,
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: TestColors.black),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, color: TestColors.black),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const Divider(height: 16),

              // Scrollable Details Body
              Expanded(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Price, Duration, Rating Row
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    '₹${sub.startingPrice.toStringAsFixed(0)}',
                                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: TestColors.navy),
                                  ),
                                  const SizedBox(width: 8),
                                  if (sub.previousPrice != null)
                                    Text(
                                      '₹${sub.previousPrice!.toStringAsFixed(0)}',
                                      style: const TextStyle(
                                        fontSize: 14,
                                        color: TestColors.textMuted,
                                        decoration: TextDecoration.lineThrough,
                                      ),
                                    ),
                                ],
                              ),
                              Text(
                                '${sub.duration} • ${sub.unitLabel}',
                                style: const TextStyle(fontSize: 11, color: TestColors.textMuted, fontWeight: FontWeight.w600),
                              ),
                            ],
                          ),

                          // Add / Quantity Controller Button
                          if (qtyInCart == 0)
                            ElevatedButton(
                              onPressed: () {
                                _store.addToCart(sub);
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: TestColors.navy,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                              child: const Text('ADD', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13)),
                            )
                          else
                            Container(
                              height: 38,
                              decoration: BoxDecoration(
                                color: TestColors.navy,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Row(
                                children: [
                                  IconButton(
                                    icon: const Icon(Icons.remove, color: Colors.white, size: 16),
                                    onPressed: () => _store.updateCartQuantity(sub.id, qtyInCart - 1),
                                  ),
                                  Text('$qtyInCart', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
                                  IconButton(
                                    icon: const Icon(Icons.add, color: Colors.white, size: 16),
                                    onPressed: () => _store.addToCart(sub),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Service Description
                      Text(
                        sub.description,
                        style: const TextStyle(fontSize: 12.5, color: TestColors.black, height: 1.35),
                      ),
                      const SizedBox(height: 20),

                      // OUR PROCESS (Numbered Vertical Timeline)
                      const Text(
                        'Our Process',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: TestColors.black),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: TestColors.background,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: TestColors.cardBorder),
                        ),
                        child: Column(
                          children: List.generate(processSteps.length, (index) {
                            final step = processSteps[index];
                            final isLast = index == processSteps.length - 1;

                            return Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Column(
                                  children: [
                                    Container(
                                      width: 26,
                                      height: 26,
                                      decoration: const BoxDecoration(
                                        color: TestColors.navy,
                                        shape: BoxShape.circle,
                                      ),
                                      child: Center(
                                        child: Text(
                                          '${step.stepNumber}',
                                          style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w800),
                                        ),
                                      ),
                                    ),
                                    if (!isLast)
                                      Container(
                                        width: 2,
                                        height: 36,
                                        color: TestColors.navy.withValues(alpha: 0.3),
                                      ),
                                  ],
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Padding(
                                    padding: const EdgeInsets.only(bottom: 12),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(step.title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: TestColors.black)),
                                        const SizedBox(height: 2),
                                        Text(step.description, style: const TextStyle(fontSize: 11, color: TestColors.textMuted, height: 1.25)),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            );
                          }),
                        ),
                      ),
                      const SizedBox(height: 20),

                      // PLEASE NOTE (Important Customer Instructions)
                      const Text(
                        'Please Note',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: TestColors.black),
                      ),
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFFBEB),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: const Color(0xFFFCD34D)),
                        ),
                        child: Column(
                          children: pleaseNotes
                              .map((note) => Padding(
                                    padding: const EdgeInsets.only(bottom: 6),
                                    child: Row(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        const Icon(Icons.info_outline_rounded, size: 16, color: Color(0xFFD97706)),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            note,
                                            style: const TextStyle(fontSize: 11.5, color: Color(0xFF92400E), height: 1.3),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ))
                              .toList(),
                        ),
                      ),
                      const SizedBox(height: 20),

                      // TOP TECHNICIANS / QUALITY GUARANTEE
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: TestColors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: TestColors.cardBorder),
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: TestColors.navy.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(Icons.verified_user_rounded, color: TestColors.navy, size: 24),
                            ),
                            const SizedBox(width: 12),
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('OneDistrict Quality Assurance', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: TestColors.black)),
                                  SizedBox(height: 2),
                                  Text('100% background-verified & skilled technicians assigned by admin.', style: TextStyle(fontSize: 11, color: TestColors.textMuted)),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
