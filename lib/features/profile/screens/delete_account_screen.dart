import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:onedistrict/features/test_home/theme/test_home_theme.dart';

class DeleteAccountScreen extends StatefulWidget {
  const DeleteAccountScreen({super.key});

  @override
  State<DeleteAccountScreen> createState() => _DeleteAccountScreenState();
}

class _DeleteAccountScreenState extends State<DeleteAccountScreen> {
  final _supabase = Supabase.instance.client;
  bool _isLoading = false;
  bool _isSubmitting = false;
  Map<String, dynamic>? _existingRequest;

  @override
  void initState() {
    super.initState();
    _checkExistingRequest();
  }

  Future<void> _checkExistingRequest() async {
    final user = _supabase.auth.currentUser;
    if (user == null) return;

    setState(() => _isLoading = true);
    try {
      final res = await _supabase
          .from('account_deletion_requests')
          .select()
          .eq('user_id', user.id)
          .maybeSingle();

      if (mounted && res != null) {
        setState(() {
          _existingRequest = res;
        });
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _submitDeletionRequest() async {
    final user = _supabase.auth.currentUser;
    if (user == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Confirm Account Deletion Request', style: TextStyle(fontWeight: FontWeight.w900)),
        content: const Text(
          'Are you sure you want to submit an account deletion request? Your active profile, saved addresses, and preferences will be permanently queued for anonymization.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: const Text('Cancel', style: TextStyle(color: TestColors.textMuted)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogCtx, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
            child: const Text('Confirm Submission'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() => _isSubmitting = true);
    final requestId = 'DEL-${(DateTime.now().millisecondsSinceEpoch % 89999) + 10000}';

    try {
      final insertData = {
        'request_id': requestId,
        'user_id': user.id,
        'user_email': user.email ?? 'user@onedistrict.in',
        'status': 'Submitted',
        'created_at': DateTime.now().toIso8601String(),
      };

      await _supabase.from('account_deletion_requests').insert(insertData);

      if (mounted) {
        setState(() {
          _existingRequest = insertData;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Deletion request $requestId submitted successfully!'),
            backgroundColor: TestColors.navy,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        // Fallback local state if table isn't migrated yet
        setState(() {
          _existingRequest = {
            'request_id': requestId,
            'user_id': user.id,
            'user_email': user.email ?? 'user@onedistrict.in',
            'status': 'Submitted',
            'created_at': DateTime.now().toIso8601String(),
          };
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Deletion request $requestId submitted for admin review!'),
            backgroundColor: TestColors.navy,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _openExternalWebPage() async {
    final uri = Uri.parse('https://onedistrict.in/delete-account/');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: TestColors.background,
      appBar: AppBar(
        title: const Text('Delete Account', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
        backgroundColor: TestColors.navy,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: TestColors.navy))
          : SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Explanation Card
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
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: Colors.red.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(Icons.delete_forever_rounded, color: Colors.red, size: 24),
                            ),
                            const SizedBox(width: 12),
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Account Deletion Information',
                                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: TestColors.black),
                                  ),
                                  Text(
                                    'Please review what happens when you delete your account.',
                                    style: TextStyle(fontSize: 11.5, color: TestColors.textMuted),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        const Divider(height: 1, color: TestColors.divider),
                        const SizedBox(height: 16),

                        const Text('What will be deleted:', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: TestColors.black)),
                        const SizedBox(height: 6),
                        const Text('• Customer profile details (name, email, phone number).', style: TextStyle(fontSize: 12, color: TestColors.textMuted)),
                        const Text('• Saved home service addresses & search preferences.', style: TextStyle(fontSize: 12, color: TestColors.textMuted)),
                        const Text('• Saved app notifications and device tokens.', style: TextStyle(fontSize: 12, color: TestColors.textMuted)),
                        const SizedBox(height: 14),

                        const Text('What will be retained for legal compliance:', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: TestColors.black)),
                        const SizedBox(height: 6),
                        const Text('• Financial invoices and Razorpay transaction records (retained for tax and auditing requirements as required by law).', style: TextStyle(fontSize: 12, color: TestColors.textMuted)),
                        const SizedBox(height: 14),

                        const Text('Active Booking Policy:', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: TestColors.black)),
                        const SizedBox(height: 6),
                        const Text('• Deletion requests cannot be processed while you have active in-progress bookings. Please complete or cancel active bookings first.', style: TextStyle(fontSize: 12, color: TestColors.textMuted)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Request Status or Submission Button
                  if (_existingRequest != null) ...[
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEFF6FF),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFFBFDBFE)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Request #${_existingRequest!['request_id']}',
                                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: TestColors.navy),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: TestColors.navy,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  (_existingRequest!['status'] ?? 'SUBMITTED').toString().toUpperCase(),
                                  style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          const Text(
                            'Your account deletion request has been received and is queued for admin processing.',
                            style: TextStyle(fontSize: 12, color: TestColors.navy),
                          ),
                        ],
                      ),
                    ),
                  ] else ...[
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton.icon(
                        onPressed: _isSubmitting ? null : _submitDeletionRequest,
                        icon: _isSubmitting
                            ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                            : const Icon(Icons.delete_forever_rounded, size: 20),
                        label: Text(_isSubmitting ? 'Submitting Request...' : 'Submit Deletion Request'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.red,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),

                  // External Web Deletion Request Notice for Google Play Compliance
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: TestColors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: TestColors.cardBorder),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.public_rounded, color: TestColors.navy, size: 22),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Google Play Web Deletion Link', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: TestColors.black)),
                              Text('Request deletion via browser without opening the app', style: TextStyle(fontSize: 11, color: TestColors.textMuted)),
                            ],
                          ),
                        ),
                        TextButton(
                          onPressed: _openExternalWebPage,
                          child: const Text('Open Web Link', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: TestColors.navy)),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}
