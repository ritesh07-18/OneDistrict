import 'package:flutter/material.dart';
import 'package:onedistrict/features/test_home/models/test_service_models.dart';
import 'package:onedistrict/features/test_home/theme/test_home_theme.dart';

class TestQuotationViewerSheet extends StatelessWidget {
  final TestBookingItem booking;
  final VoidCallback onApproved;
  final VoidCallback onRejected;

  const TestQuotationViewerSheet({
    super.key,
    required this.booking,
    required this.onApproved,
    required this.onRejected,
  });

  static Future<void> show(
    BuildContext context, {
    required TestBookingItem booking,
    required VoidCallback onApproved,
    required VoidCallback onRejected,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => TestQuotationViewerSheet(
        booking: booking,
        onApproved: onApproved,
        onRejected: onRejected,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final quotation = booking.quotation;

    if (quotation == null) {
      return Container(
        padding: const EdgeInsets.all(24),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: const Text('No quotation found for this booking.'),
      );
    }

    return Container(
      decoration: const BoxDecoration(
        color: TestColors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.only(
        top: 20,
        left: 20,
        right: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Bar
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: TestColors.navy.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.request_quote_rounded,
                    color: TestColors.navy, size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Quotation #${quotation.quotationId}',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: TestColors.black,
                      ),
                    ),
                    Text(
                      'Booking: ${booking.id} • ${booking.serviceName}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: TestColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close, color: TestColors.black),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Divider(height: 1, color: TestColors.divider),
          const SizedBox(height: 16),

          // Problem Identified Box
          const Text(
            'Problem Identified by Technician',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: TestColors.black,
            ),
          ),
          const SizedBox(height: 6),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: TestColors.background,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: TestColors.cardBorder),
            ),
            child: Text(
              quotation.problemIdentified,
              style: const TextStyle(
                fontSize: 13,
                color: TestColors.black,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Itemized Charges Breakdown
          const Text(
            'Itemized Material & Labor Charges',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: TestColors.black,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: TestColors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: TestColors.cardBorder),
            ),
            child: Column(
              children: [
                ...quotation.items.map(
                  (item) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            '• ${item.title}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: TestColors.black,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        Text(
                          '₹${item.cost.toStringAsFixed(0)}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: TestColors.black,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const Divider(height: 16, color: TestColors.divider),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Material Subtotal',
                        style: TextStyle(
                            fontSize: 11, color: TestColors.textMuted)),
                    Text('₹${quotation.materialCost.toStringAsFixed(0)}',
                        style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: TestColors.black)),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Labor Charges',
                        style: TextStyle(
                            fontSize: 11, color: TestColors.textMuted)),
                    Text('₹${quotation.labourCharges.toStringAsFixed(0)}',
                        style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: TestColors.black)),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Platform & Safety Fee',
                        style: TextStyle(
                            fontSize: 11, color: TestColors.textMuted)),
                    Text('₹${quotation.additionalCharges.toStringAsFixed(0)}',
                        style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: TestColors.black)),
                  ],
                ),
                const Divider(height: 16, color: TestColors.divider),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Total Quotation',
                            style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: TestColors.black)),
                        Text('Est. Time: ${quotation.expectedCompletionTime}',
                            style: const TextStyle(
                                fontSize: 10, color: TestColors.textMuted)),
                      ],
                    ),
                    Text(
                      '₹${quotation.totalAmount.toStringAsFixed(0)}',
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                        color: TestColors.navy,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Action Buttons: Accept / Reject
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () {
                    Navigator.pop(context);
                    onRejected();
                  },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: TestColors.black,
                    side: const BorderSide(color: TestColors.cardBorder),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text('Reject / Clarify',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.pop(context);
                    onApproved();
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: TestColors.navy,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text(
                    'Accept & Start Work',
                    style: TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
