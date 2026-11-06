import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:onedistrict/features/profile/widgets/legal_text.dart';
import 'package:onedistrict/l10n/language_provider.dart';
import 'package:onedistrict/features/profile/constants/legal_documents.dart';
import 'package:onedistrict/features/test_home/theme/test_home_theme.dart';

class TermsScreen extends StatelessWidget {
  const TermsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final isHindi = Provider.of<LanguageProvider>(context).isHindi;
    return Scaffold(
      backgroundColor: TestColors.background,
      appBar: AppBar(
        title: Text(isHindi ? 'नियम एवं शर्तें' : 'Terms & Conditions', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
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
          child: LegalText(
            content: isHindi ? LegalContent.termsHi : LegalContent.termsEn,
          ),
        ),
      ),
    );
  }
}
