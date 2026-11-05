import 'package:flutter/material.dart';
import 'package:onedistrict/features/profile/screens/booking_guidelines_screen.dart';
import 'package:onedistrict/features/profile/screens/cancellation_refund_policy_screen.dart';
import 'package:onedistrict/features/profile/screens/contact_us_screen.dart';
import 'package:onedistrict/features/profile/screens/customer_chat_screen.dart';
import 'package:onedistrict/features/test_home/theme/test_home_theme.dart';

class HelpSupportScreen extends StatelessWidget {
  const HelpSupportScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: TestColors.background,
      appBar: AppBar(
        title: const Text('Help & FAQs', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
        backgroundColor: TestColors.navy,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          // Header Card
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: TestColors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: TestColors.cardBorder),
              boxShadow: TestDecorations.cardShadow,
            ),
            child: Column(
              children: [
                const Icon(Icons.help_center_rounded, color: TestColors.navy, size: 36),
                const SizedBox(height: 8),
                const Text('How can we help you?', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: TestColors.black)),
                const SizedBox(height: 4),
                const Text('Frequently Asked Questions & Service Booking Guidelines', style: TextStyle(fontSize: 12, color: TestColors.textMuted)),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  height: 44,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Navigator.push(context, MaterialPageRoute(builder: (_) => const CustomerChatScreen()));
                    },
                    icon: const Icon(Icons.chat_bubble_rounded, size: 18),
                    label: const Text('Chat with Live Support', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: TestColors.navy,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Guidelines Quick Tile
          GestureDetector(
            onTap: () {
              Navigator.push(context, MaterialPageRoute(builder: (_) => const BookingGuidelinesScreen()));
            },
            child: Container(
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
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.assignment_turned_in_rounded, color: TestColors.navy, size: 22),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Service Booking Guidelines', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: TestColors.black)),
                        Text('Learn how bookings, materials, inspections & payments work', style: TextStyle(fontSize: 11, color: TestColors.textMuted)),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right, color: TestColors.navy),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),

          // FAQ Accordion Cards
          _faqTile(
            question: 'How does OneDistrict assign service professionals?',
            answer: 'When you confirm a booking, OneDistrict reviews partner availability, location, and verified skill badges to assign a suitable background-checked professional to your service location.',
          ),
          _faqTile(
            question: 'How does material procurement and pricing work?',
            answer: 'Labour prices are clearly shown during booking. For repairs requiring extra spare parts or materials, the partner submits an itemized material estimate for your approval before purchasing or installing.',
          ),
          _faqTile(
            question: 'What is the site inspection and quotation process?',
            answer: 'For complex jobs like Home Painting or Custom Home Improvement, a technician performs a site survey and submits an itemized quotation (materials, labor, prep). Work begins only after you approve the quotation.',
          ),
          _faqTile(
            question: 'Can I cancel or reschedule my booking?',
            answer: 'Yes! Free cancellations are permitted up to 2 hours before the scheduled time slot. You can manage cancellations directly inside My Bookings.',
          ),
          _faqTile(
            question: 'How do I raise a dispute or request a refund?',
            answer: 'You can contact customer support via email at ritesh@onedistrict.in or call +91 7398500509. Approved refunds are processed back to your original payment method in 3 to 5 business days.',
          ),
          const SizedBox(height: 20),

          // Help Quick Actions
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () {
                    Navigator.push(context, MaterialPageRoute(builder: (_) => const CancellationRefundPolicyScreen()));
                  },
                  icon: const Icon(Icons.receipt_long_rounded, size: 16),
                  label: const Text('Refund Policy', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: TestColors.navy,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () {
                    Navigator.push(context, MaterialPageRoute(builder: (_) => const ContactUsScreen()));
                  },
                  icon: const Icon(Icons.headset_mic_rounded, size: 16),
                  label: const Text('Contact Support', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: TestColors.navy,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _faqTile({required String question, required String answer}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: TestColors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: TestColors.cardBorder),
      ),
      child: ExpansionTile(
        title: Text(question, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: TestColors.black)),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        iconColor: TestColors.navy,
        collapsedIconColor: TestColors.navy,
        children: [
          Text(answer, style: const TextStyle(fontSize: 12, color: TestColors.textMuted, height: 1.4)),
        ],
      ),
    );
  }
}
