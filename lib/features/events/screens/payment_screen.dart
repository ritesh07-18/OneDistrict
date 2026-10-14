import 'package:flutter/material.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';
import 'package:onedistrict/core/theme/app_colors.dart';
import 'package:onedistrict/core/widgets/one_district_three_dot_loader.dart';
import 'package:onedistrict/features/events/models/event_models.dart';
import 'package:onedistrict/features/events/services/event_service.dart';
import 'package:onedistrict/features/events/services/razorpay_service.dart';
import 'package:onedistrict/features/events/screens/booking_success_screen.dart';

/// Payment step. The booking already exists (pending).
///
/// Every event is paid through the Razorpay gateway — there is no other
/// payment method. The user pays via the Razorpay checkout. On success the
/// Edge Function verifies the signature server-side and confirms the booking
/// automatically (QR becomes usable).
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
  bool _verifying = false;
  bool _needVerify = false; // payment succeeded but confirmation pending

  Razorpay? _razorpay;
  String _lastOrderId = '';
  String _lastPaymentId = '';
  String _lastSignature = '';

  @override
  void initState() {
    super.initState();
    _razorpay = Razorpay();
    _razorpay!.on(Razorpay.EVENT_PAYMENT_SUCCESS, _handlePaymentSuccess);
    _razorpay!.on(Razorpay.EVENT_PAYMENT_ERROR, _handlePaymentError);
    _razorpay!.on(Razorpay.EVENT_EXTERNAL_WALLET, _handleExternalWallet);
  }

  @override
  void dispose() {
    _razorpay?.clear();
    _razorpay = null;
    super.dispose();
  }

  // ── Gateway flow ──────────────────────────────────────────────────────

  Future<void> _payWithRazorpay() async {
    if (_submitting || _verifying) return;
    setState(() {
      _submitting = true;
      _needVerify = false;
    });
    try {
      final order = await RazorpayService.createOrder(
        bookingId: widget.booking.id,
      );
      if (!mounted) return;
      final options = RazorpayService.checkoutOptions(
        orderId: order['order_id'].toString(),
        amountPaise: (order['amount_paise'] as num).toInt(),
        currency: order['currency']?.toString() ?? 'INR',
        eventName: widget.event.name,
        bookingNo: widget.booking.bookingNo,
        contact: widget.booking.mobile,
        email: widget.booking.email,
      );
      setState(() => _submitting = false);
      _razorpay?.open(options);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _needVerify = false;
      });
      _showMsg(
        e is RazorpayException ? e.message : 'Could not start payment. Try again.',
      );
    }
  }

  Future<void> _handlePaymentSuccess(PaymentSuccessResponse? response) async {
    if (!mounted || response == null) return;
    _lastOrderId = response.orderId ?? '';
    _lastPaymentId = response.paymentId ?? '';
    _lastSignature = response.signature ?? '';
    await _verifyLastPayment();
  }

  Future<void> _verifyLastPayment() async {
    if (_verifying || _submitting) return;
    setState(() {
      _verifying = true;
      _needVerify = false;
    });
    try {
      await RazorpayService.verifyAndConfirm(
        bookingId: widget.booking.id,
        orderId: _lastOrderId,
        paymentId: _lastPaymentId,
        signature: _lastSignature,
      );
      final confirmed = await EventService.fetchBooking(widget.booking.id);
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => BookingSuccessScreen(
            booking: confirmed,
            event: widget.event,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _verifying = false;
        _needVerify = true;
      });
      _showMsg(
        e is RazorpayException
            ? 'Payment succeeded but booking confirmation is pending. '
                '${e.message}'
            : 'Payment succeeded but booking confirmation is pending. '
                'Tap "Verify again" to finish.',
      );
    }
  }

  Future<void> _handlePaymentError(PaymentFailureResponse? response) async {
    if (!mounted) return;
    setState(() => _submitting = false);
    final code = response?.code;
    _showMsg(
      code == 2
          ? 'Payment cancelled. You can try again.'
          : 'Payment failed. Please try again or contact the organizer.',
    );
  }

  void _handleExternalWallet(ExternalWalletResponse? response) {
    // External wallet (Google Pay etc.) was selected — nothing to do here;
    // the success/error event fires from the checkout itself.
  }

  void _showMsg(String msg) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(duration: const Duration(seconds: 3), content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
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
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHighest.withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'ONLINE PAYMENT',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1,
                          color: AppColors.primary,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.shield_outlined, size: 18, color: AppColors.primary),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'You will pay ${formatINR(widget.booking.totalAmount)} securely via '
                              'Razorpay (UPI, cards, netbanking & wallets). Your booking is '
                              'confirmed automatically once payment succeeds.',
                              style: const TextStyle(fontSize: 12.5, height: 1.4),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.lock_outline, size: 18, color: AppColors.primary),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Razorpay is the only accepted payment method for this event. '
                              'No other payment options are available.',
                              style: const TextStyle(fontSize: 12.5, height: 1.4),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (_needVerify) ...[
                  const SizedBox(height: 12),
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
                            'Your payment was received. Tap "Verify again" to confirm your booking.',
                            style: TextStyle(fontSize: 12.5),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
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
                child: !_needVerify
                    ? FilledButton.icon(
                        onPressed: _submitting || _verifying ? null : _payWithRazorpay,
                        icon: _submitting
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: OneDistrictThreeDotLoader(color: Colors.white),
                              )
                            : const Icon(Icons.bolt),
                        label: Text(
                          _submitting ? 'Starting…' : 'Pay ${formatINR(widget.booking.totalAmount)}',
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                        ),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        ),
                      )
                    : FilledButton.icon(
                        onPressed: _verifying ? null : _verifyLastPayment,
                        icon: _verifying
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: OneDistrictThreeDotLoader(color: Colors.white),
                              )
                            : const Icon(Icons.verified),
                        label: Text(
                          _verifying ? 'Confirming…' : 'VERIFY AGAIN',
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