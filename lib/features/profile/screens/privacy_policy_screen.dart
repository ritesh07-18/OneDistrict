import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:onedistrict/features/profile/widgets/legal_text.dart';
import 'package:onedistrict/l10n/language_provider.dart';
import 'package:onedistrict/features/profile/constants/legal_documents.dart';
import 'package:onedistrict/features/test_home/theme/test_home_theme.dart';

class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  Future<void> openWebsite() async {
    final uri = Uri.parse('https://onedistrict.in/privacy-policy/');
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final isHindi = Provider.of<LanguageProvider>(context).isHindi;
    return Scaffold(
      backgroundColor: TestColors.background,
      appBar: AppBar(
        title: Text(isHindi ? 'गोपनीयता नीति' : 'Privacy Policy', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
        backgroundColor: TestColors.navy,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            tooltip: 'View on website',
            onPressed: openWebsite,
            icon: const Icon(Icons.public),
          ),
        ],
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
          child: LegalText(
            content: isHindi ? LegalContent.privacyHi : LegalContent.privacyEn,
          ),
        ),
      ),
    );
  }
}
