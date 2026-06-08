import 'package:flutter/material.dart';

class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Privacy Policy'),
        backgroundColor: const Color(0xFF0A2E8A),
        foregroundColor: Colors.white,
      ),
      body: const SingleChildScrollView(
        padding: EdgeInsets.all(16),
        child: Text(
          '''
OneDistrict respects your privacy.

Information We Collect:
• Name and email address
• Listings submitted by users
• Uploaded images
• Contact information provided in listings

How We Use Information:
• To display listings
• To manage user accounts
• To improve app services
• To prevent misuse and fraud

Data Sharing:
We do not sell user data to third parties.

Content Responsibility:
Users are responsible for information they publish.

Contact:
ritesh@onedistrict.in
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