import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../models/event_models.dart';
import '../services/event_service.dart';
import 'booking_success_screen.dart';

/// Payment step. The booking already exists (pending). Tapping "I have paid"
/// only records that payment evidence was submitted — the booking is NEVER
/// self-confirmed; an admin must verify the payment.
class PaymentScreen extends StatefulWidget {
  final Booking booking;
  final Event event;
  final EventPaymentSettings paymentSettings;

  const PaymentScreen({
    super.key,
    required this.booking,
    required this.event,
    required this.paymentSettings,
  });

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  bool _submitting = false;

  Future<void> _iHavePaid() async {
    setState(() => _submitting = true);
    try {
      await EventService.submitPayment(widget.booking.id);
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => BookingSuccessScreen(
            booking: widget.booking,
            event: widget.event,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _submitting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Could not send your payment confirmation. Please try again. '
            'Your booking ID is ${widget.booking.bookingNo}.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final ps = widget.paymentSettings;
    return Scaffold(
      appBar: AppBar(title: const Text('Payment')),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  color: scheme.primaryContainer.withValues(alpha: 0.35),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        const Icon(Icons.confirmation_number, color: AppColors.primary),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Booking ID: ${widget.booking.bookingNo}',
                                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                              ),
                              Text(
                                '${widget.booking.totalTickets} ticket(s)  ·  ${formatINR(widget.booking.totalAmount)}',
                                style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Pay ${formatINR(widget.booking.totalAmount)}',
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 4),
                Text(
                  'to ${widget.event.name} · ${widget.event.venueDisplay}',
                  style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
                ),
                const SizedBox(height: 18),

                // UPI / manual instructions
                if (ps.upiId.isNotEmpty || ps.upiQrImage.isNotEmpty || ps.bankDetails.isNotEmpty)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'PAYMENT INSTRUCTIONS',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1,
                              color: AppColors.primary,
                            ),
                          ),
                          const SizedBox(height: 10),
                          if (ps.upiQrImage.isNotEmpty)
                            Center(
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: CachedNetworkImage(
                                  imageUrl: ps.upiQrImage,
                                  width: 170,
                                  height: 170,
                                  fit: BoxFit.contain,
                                  placeholder: (_, _) => const SizedBox(
                                    width: 170,
                                    height: 170,
                                    child: Center(child: CircularProgressIndicator()),
                                  ),
                                  errorWidget: (_, _, _) => const SizedBox(
                                    width: 170,
                                    height: 170,
                                  ),
                                ),
                              ),
                            ),
                          if (ps.upiId.isNotEmpty) ...[
                            if (ps.upiQrImage.isNotEmpty) const SizedBox(height: 10),
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: const Icon(Icons.qr_code, color: AppColors.primary),
                              title: const Text('UPI ID'),
                              subtitle: Text(ps.upiId, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                            ),
                          ],
                          if (ps.bankDetails.isNotEmpty)
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: const Icon(Icons.account_balance, color: AppColors.primary),
                              title: const Text('Bank Details'),
                              subtitle: Text(ps.bankDetails),
                            ),
                        ],
                      ),
                    ),
                  )
                else
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.money_off, color: AppColors.statusPending(context)),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Payment details for this event are not set yet. Please pay via the organizer and then tap "I have paid".',
                            style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
                          ),
                        ),
                      ],
                    ),
                  ),
                if (ps.instructions.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerHighest.withValues(alpha: 0.4),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.info_outline, size: 18, color: AppColors.primary),
                        const SizedBox(width: 8),
                        Expanded(child: Text(ps.instructions, style: const TextStyle(fontSize: 13))),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.statusTint(context, AppColors.statusPending(context)),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.verified_user_outlined, size: 18),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'After payment, tap "I have paid". An organizer verifies your payment manually and confirms the booking. '
                          'Your booking will show as "Pending" until then.',
                          style: TextStyle(fontSize: 12.5),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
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
                  onPressed: _submitting ? null : _iHavePaid,
                  icon: _submitting
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Icon(Icons.check_circle),
                  label: Text(
                    _submitting ? 'Sending…' : 'I HAVE PAID',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.success,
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