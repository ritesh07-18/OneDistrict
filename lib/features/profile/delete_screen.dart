import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

class DeleteAccountScreen extends StatelessWidget {
  const DeleteAccountScreen({super.key});

  Future<void> openDeletePage() async {
    final uri = Uri.parse(
      'https://onedistrict.in/delete-account',
    );

    await launchUrl(
      uri,
      mode: LaunchMode.externalApplication,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Delete Account'),
        backgroundColor: const Color(0xFF0A2E8A),
        foregroundColor: Colors.white,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment:
              CrossAxisAlignment.start,
          children: [
            const Text(
              'Account Deletion Request',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
              ),
            ),
            SizedBox(height: 16),
            const Text(
              'To request deletion of your OneDistrict account and associated data, please visit our account deletion page.',
            ),
            SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: openDeletePage,
                style: ElevatedButton.styleFrom(
                  backgroundColor:
                      Color(0xFF0A2E8A),
                  foregroundColor:
                      Colors.white,
                ),
                child: const Text(
                  'Request Account Deletion',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}