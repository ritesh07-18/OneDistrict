import 'package:flutter/material.dart';

class TermsScreen extends StatelessWidget {
  const TermsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Terms & Conditions'),
        backgroundColor: const Color(0xFF0A2E8A),
        foregroundColor: Colors.white,
      ),
      body: const SingleChildScrollView(
        padding: EdgeInsets.all(16),
        child: Text(
          '''
By using OneDistrict, you agree to the following terms:

• Users are responsible for their listings.
• Illegal, misleading or prohibited content is not allowed.
• Admins may edit, reject or remove listings when necessary.
• Users must provide accurate information.
• OneDistrict is not responsible for transactions between users.
• Violation of terms may result in account restrictions.

Thank you for using OneDistrict.
''',
          style: TextStyle(
            fontSize: 16,
            height: 1.6,
          ),
        ),
      ),
    );
  }
}