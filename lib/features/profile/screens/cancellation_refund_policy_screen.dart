import 'package:flutter/material.dart';
import 'package:onedistrict/features/test_home/theme/test_home_theme.dart';

class CancellationRefundPolicyScreen extends StatelessWidget {
  const CancellationRefundPolicyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: TestColors.background,
      appBar: AppBar(
        title: const Text('Cancellation & Refund Policy', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
        backgroundColor: TestColors.navy,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: TestColors.cardBorder),
            boxShadow: TestDecorations.cardShadow,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: const [
              Text('Cancellation & Refund Policy', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: TestColors.black)),
              SizedBox(height: 4),
              Text('Last Updated: November 2026', style: TextStyle(fontSize: 11, color: TestColors.textMuted)),
              Divider(height: 24, color: TestColors.divider),

              Text('1. Booking Cancellations', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: TestColors.navy)),
              SizedBox(height: 6),
              Text(
                'Customers can request booking cancellations directly through the OneDistrict application before the assigned professional arrives at the service location.',
                style: TextStyle(fontSize: 12.5, color: TestColors.black, height: 1.4),
              ),
              SizedBox(height: 16),

              Text('2. Cancellation Timelines & Fees', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: TestColors.navy)),
              SizedBox(height: 6),
              Text(
                '• Free Cancellation: Cancellations made at least 2 hours before the scheduled time slot carry zero cancellation fees.\n'
                '• Post-Dispatch Cancellation: If a cancellation is requested after the professional has been dispatched to the service address, a nominal convenience fee of ₹49 may be deducted from the advance payment.',
                style: TextStyle(fontSize: 12.5, color: TestColors.black, height: 1.4),
              ),
              SizedBox(height: 16),

              Text('3. Inspection & Quotation Services', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: TestColors.navy)),
              SizedBox(height: 6),
              Text(
                'For inspection and quotation-based services (such as Home Painting or Custom Home Improvement), the inspection visit fee (if applicable) is non-refundable once the technician completes the site survey and delivers the itemized quote.',
                style: TextStyle(fontSize: 12.5, color: TestColors.black, height: 1.4),
              ),
              SizedBox(height: 16),

              Text('4. Refund Evaluation & Timelines', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: TestColors.navy)),
              SizedBox(height: 6),
              Text(
                'Approved refunds are credited back to the original payment source (bank account, UPI, credit/debit card) via our secure payment gateway partner Razorpay within 3 to 5 business days.',
                style: TextStyle(fontSize: 12.5, color: TestColors.black, height: 1.4),
              ),
              SizedBox(height: 16),

              Text('5. Service Unfulfillment Guarantees', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: TestColors.navy)),
              SizedBox(height: 6),
              Text(
                'If OneDistrict or an assigned professional is unable to fulfill a confirmed booking due to unavoidable circumstances, a 100% full refund will be processed automatically without any deductions.',
                style: TextStyle(fontSize: 12.5, color: TestColors.black, height: 1.4),
              ),
              SizedBox(height: 16),

              Text('6. Raising a Refund Request', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: TestColors.navy)),
              SizedBox(height: 6),
              Text(
                'To raise a dispute or check refund status, please contact support via the Help & Support section or email us at ritesh@onedistrict.in with your Booking Reference ID.',
                style: TextStyle(fontSize: 12.5, color: TestColors.black, height: 1.4),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
