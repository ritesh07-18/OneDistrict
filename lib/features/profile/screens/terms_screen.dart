import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:onedistrict/features/profile/widgets/legal_text.dart';
import 'package:onedistrict/l10n/language_provider.dart';
import 'package:onedistrict/features/profile/constants/legal_documents.dart';

class TermsScreen extends StatelessWidget {
  const TermsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final isHindi = Provider.of<LanguageProvider>(context).isHindi;
    return Scaffold(
      appBar: AppBar(
        title: Text(isHindi ? 'नियम एवं शर्तें' : 'Terms & Conditions'),
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: LegalText(
          content: isHindi ? LegalContent.termsHi : LegalContent.termsEn,
        ),
      ),
    );
  }
}