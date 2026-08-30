import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/widgets/legal_text.dart';
import '../../language_provider.dart';
import 'legal_content.dart';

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