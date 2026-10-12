import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:onedistrict/features/profile/widgets/legal_text.dart';
import 'package:onedistrict/l10n/language_provider.dart';
import 'package:onedistrict/features/profile/constants/legal_documents.dart';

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
      appBar: AppBar(
        title: Text(isHindi ? 'गोपनीयता नीति' : 'Privacy Policy'),
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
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
        child: LegalText(
          content: isHindi ? LegalContent.privacyHi : LegalContent.privacyEn,
        ),
      ),
    );
  }
}