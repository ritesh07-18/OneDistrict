import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:onedistrict/features/test_home/theme/test_home_theme.dart';

class ContactUsScreen extends StatelessWidget {
  const ContactUsScreen({super.key});

  Future<void> _makeCall(String phone) async {
    final uri = Uri.parse('tel:$phone');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }

  Future<void> _sendEmail(String email) async {
    final uri = Uri.parse('mailto:$email?subject=OneDistrict%20Customer%20Support%20Enquiry');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }

  Future<void> _openWhatsApp(String phone) async {
    final uri = Uri.parse('https://wa.me/${phone.replaceAll('+', '').replaceAll(' ', '')}?text=Hello%20OneDistrict%20Support');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    const supportPhone = '+917398500509';
    const supportEmail = 'ritesh@onedistrict.in';

    return Scaffold(
      backgroundColor: TestColors.background,
      appBar: AppBar(
        title: const Text('Contact Us', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
        backgroundColor: TestColors.navy,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            // Header Card
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: TestColors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: TestColors.cardBorder),
                boxShadow: TestDecorations.cardShadow,
              ),
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: TestColors.navy.withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.support_agent_rounded, color: TestColors.navy, size: 36),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'OneDistrict Support Center',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: TestColors.black),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'We are here to assist with your bookings, service quality enquiries, or refund requests.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, color: TestColors.textMuted),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Functional Direct Actions
            _contactCard(
              icon: Icons.phone_rounded,
              title: 'Call Support Helpline',
              subtitle: '+91 7398500509 (Available 9 AM - 8 PM IST)',
              buttonText: 'Call Now',
              color: const Color(0xFF16A34A),
              onTap: () => _makeCall(supportPhone),
            ),
            const SizedBox(height: 14),

            _contactCard(
              icon: Icons.email_rounded,
              title: 'Email Customer Support',
              subtitle: 'ritesh@onedistrict.in (Response within 24 hours)',
              buttonText: 'Send Email',
              color: TestColors.navy,
              onTap: () => _sendEmail(supportEmail),
            ),
            const SizedBox(height: 14),

            _contactCard(
              icon: Icons.chat_rounded,
              title: 'WhatsApp Live Assistance',
              subtitle: 'Chat directly with support regarding active orders',
              buttonText: 'Open Chat',
              color: const Color(0xFF25D366),
              onTap: () => _openWhatsApp(supportPhone),
            ),
            const SizedBox(height: 24),

            // District Address Information
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: TestColors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: TestColors.cardBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: const [
                  Text('Official Registered Location', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: TestColors.black)),
                  SizedBox(height: 6),
                  Text('OneDistrict Headquarters', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: TestColors.navy)),
                  Text('Civil Lines, Balrampur, Uttar Pradesh - 271201, India', style: TextStyle(fontSize: 11.5, color: TestColors.textMuted)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _contactCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required String buttonText,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: TestColors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: TestColors.cardBorder),
        boxShadow: TestDecorations.cardShadow,
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: TestColors.black)),
                const SizedBox(height: 2),
                Text(subtitle, style: const TextStyle(fontSize: 11, color: TestColors.textMuted)),
              ],
            ),
          ),
          ElevatedButton(
            onPressed: onTap,
            style: ElevatedButton.styleFrom(
              backgroundColor: color,
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            child: Text(buttonText, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
  }
}
