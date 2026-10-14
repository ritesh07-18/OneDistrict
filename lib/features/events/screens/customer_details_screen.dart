import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:onedistrict/core/theme/app_colors.dart';
import 'package:onedistrict/core/widgets/one_district_three_dot_loader.dart';
import 'package:onedistrict/features/events/models/event_models.dart';
import 'package:onedistrict/features/events/screens/booking_summary_screen.dart';

/// Collects the basic customer information before booking.
/// Pre-fills name (profiles.name) and mobile (auth phone) so repeat bookings
/// never re-ask for known data.
class CustomerDetailsScreen extends StatefulWidget {
  final Event event;
  final List<EventTicketType> ticketTypes;
  final Map<String, int> quantities;
  final EventPaymentSettings paymentSettings;

  const CustomerDetailsScreen({
    super.key,
    required this.event,
    required this.ticketTypes,
    required this.quantities,
    required this.paymentSettings,
  });

  @override
  State<CustomerDetailsScreen> createState() => _CustomerDetailsScreenState();
}

class _CustomerDetailsScreenState extends State<CustomerDetailsScreen> {
  final _name = TextEditingController();
  final _mobile = TextEditingController();
  final _email = TextEditingController();
  bool _loadingPrefill = true;

  @override
  void initState() {
    super.initState();
    _prefill();
  }

  Future<void> _prefill() async {
    final user = Supabase.instance.client.auth.currentUser;
    final prefilledMobile = _mobileFromUser(user);
    if (prefilledMobile != null) _mobile.text = prefilledMobile;

    var name = user?.userMetadata?['name']?.toString().trim() ?? '';
    if (name.isEmpty && user != null) {
      try {
        final data = await Supabase.instance.client
            .from('profiles')
            .select('name')
            .eq('id', user.id)
            .maybeSingle();
        name = data?['name']?.toString().trim() ?? '';
      } catch (_) {}
    }
    if (name.isNotEmpty) _name.text = name;
    if (mounted) setState(() => _loadingPrefill = false);
  }

  /// Auth mobile is stored as `<phone>@onedistrict.app` (synthesised email).
  String? _mobileFromUser(User? user) {
    final email = user?.email ?? '';
    final marker = '@onedistrict.app';
    if (email.endsWith(marker) && email.length > marker.length) {
      final maybePhone = email.substring(0, email.length - marker.length);
      if (maybePhone.length >= 10 && maybePhone.replaceAll(RegExp(r'\D'), '').length == maybePhone.length) {
        return maybePhone;
      }
    }
    return null;
  }

  String? _validateMobile(String v) {
    final digits = v.replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) return 'Mobile number is required';
    if (digits.length < 10) return 'Enter a valid 10-digit mobile number';
    return null;
  }

  void _continue() {
    final name = _name.text.trim();
    final mobile = _mobile.text.trim();
    final email = _email.text.trim();
    if (name.isEmpty) {
      _snack('Please enter your full name.');
      return;
    }
    final mobileError = _validateMobile(mobile);
    if (mobileError != null) {
      _snack(mobileError);
      return;
    }
    if (email.isNotEmpty && !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      _snack('Please enter a valid email address.');
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => BookingSummaryScreen(
          event: widget.event,
          ticketTypes: widget.ticketTypes,
          quantities: widget.quantities,
          paymentSettings: widget.paymentSettings,
          customerName: name,
          mobile: mobile,
          email: email,
        ),
      ),
    );
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(duration: const Duration(seconds: 3), content: Text(message)));
  }

  @override
  void dispose() {
    _name.dispose();
    _mobile.dispose();
    _email.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Your Details')),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (_loadingPrefill)
                    const OneDistrictThreeDotLoader()
                  else
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: scheme.primaryContainer.withValues(alpha: 0.3),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.info_outline, size: 18, color: AppColors.primary),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Your name and number are pre-filled from your profile.',
                              style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
                            ),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 18),
                  TextField(
                    controller: _name,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Full Name *',
                      prefixIcon: Icon(Icons.person_outline),
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _mobile,
                    keyboardType: TextInputType.phone,
                    maxLength: 10,
                    decoration: const InputDecoration(
                      labelText: 'Mobile Number *',
                      prefixText: '+91  ',
                      counterText: '',
                      prefixIcon: Icon(Icons.phone_outlined),
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'Email (optional)',
                      prefixIcon: Icon(Icons.mail_outline),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'Ticket confirmations and your digital tickets will reference this name and number.',
                    style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: SizedBox(
                width: double.infinity,
                height: 54,
                child: FilledButton.icon(
                  onPressed: _continue,
                  icon: const Icon(Icons.arrow_forward),
                  label: const Text(
                    'Continue',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                  style: FilledButton.styleFrom(
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}