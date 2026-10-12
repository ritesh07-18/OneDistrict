import 'package:flutter/material.dart';
import 'package:onedistrict/core/theme/app_colors.dart';
import 'package:onedistrict/features/events/models/event_models.dart';
import 'package:onedistrict/features/events/services/event_service.dart';
import 'package:onedistrict/features/events/screens/my_tickets_screen.dart';

/// Shown right after a successful Razorpay payment. The booking is confirmed
/// automatically once the gateway verifies the payment signature.
class BookingSuccessScreen extends StatefulWidget {
  final Booking booking;
  final Event event;

  const BookingSuccessScreen({
    super.key,
    required this.booking,
    required this.event,
  });

  @override
  State<BookingSuccessScreen> createState() => _BookingSuccessScreenState();
}

class _BookingSuccessScreenState extends State<BookingSuccessScreen> {
  Booking _booking = const Booking(
    id: '',
    bookingNo: '',
    userId: '',
    eventId: '',
    customerName: '',
    mobile: '',
    email: '',
    totalTickets: 0,
    totalAmount: 0,
    paymentMethod: 'gateway',
    paymentStatus: 'pending',
    bookingStatus: 'pending',
    paymentRef: '',
  );
  bool _refreshing = false;

  @override
  void initState() {
    super.initState();
    _booking = widget.booking;
    _refresh();
  }

  /// Pull fresh status so "pending → confirmed" shows immediately after the
  /// gateway confirmation without a manual restart.
  Future<void> _refresh() async {
    setState(() => _refreshing = true);
    try {
      final fresh = await EventService.fetchBooking(widget.booking.id);
      if (mounted) setState(() => _booking = fresh);
    } catch (_) {
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final confirmed = _booking.bookingStatus == 'confirmed';
    final cancelled = _booking.bookingStatus == 'cancelled';
    return Scaffold(
      appBar: AppBar(
        title: const Text('Booking'),
        automaticallyImplyLeading: false,
        actions: [
          IconButton(
            onPressed: _refreshing ? null : _refresh,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      backgroundColor: confirmed ? AppColors.statusTint(context, AppColors.statusFulfilled(context)) : null,
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  const SizedBox(height: 28),
                  _headerIcon(scheme, confirmed, cancelled),
                  const SizedBox(height: 18),
                  Text(
                    confirmed
                        ? 'Booking Confirmed!'
                        : (cancelled ? 'Booking Cancelled' : 'Booking Requested'),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                      color: confirmed
                          ? AppColors.statusFulfilled(context)
                          : (cancelled
                              ? AppColors.statusCancelled(context)
                              : scheme.onSurface),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    confirmed
                        ? 'Your tickets are ready. Scan the QR at the venue entry.'
                        : 'Your payment confirmation is being processed. '
                            'Once confirmed, your tickets will appear below.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 14, height: 1.4, color: scheme.onSurfaceVariant),
                  ),
                  const SizedBox(height: 26),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          _row('Booking ID', _booking.bookingNo),
                          _row('Event', widget.event.name),
                          _row('Tickets', '${_booking.totalTickets}'),
                          _row('Total', formatINR(_booking.totalAmount)),
                          _row(
                            'Payment',
                            _booking.paymentStatus == 'verified'
                                ? 'Verified'
                                : (_booking.paymentStatus == 'submitted' ? 'Submitted' : 'Pending'),
                          ),
                          const Divider(height: 20),
                          _row(
                            'Status',
                            _booking.bookingStatus.toUpperCase(),
                            valueColor: confirmed
                                ? AppColors.statusFulfilled(context)
                                : (cancelled
                                    ? AppColors.statusCancelled(context)
                                    : AppColors.statusPending(context)),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'Your booking ID was sent in the confirmation. '
                    'Keep this screen or the digital ticket ready for entry.',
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
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: double.infinity,
                    height: 54,
                    child: FilledButton.icon(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const MyTicketsScreen()),
                        );
                      },
                      icon: const Icon(Icons.confirmation_number),
                      label: const Text(
                        'VIEW MY TICKETS',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                      ),
                      style: FilledButton.styleFrom(
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: () => Navigator.of(context).popUntil((route) => route.isFirst),
                    child: const Text('Back to Home'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _headerIcon(ColorScheme scheme, bool confirmed, bool cancelled) {
    final color = confirmed
        ? AppColors.statusFulfilled(context)
        : (cancelled ? AppColors.statusCancelled(context) : AppColors.statusPending(context));
    return Container(
      width: 84,
      height: 84,
      decoration: BoxDecoration(
        color: AppColors.statusTint(context, color),
        shape: BoxShape.circle,
      ),
      child: Icon(
        confirmed
            ? Icons.check_circle
            : (cancelled ? Icons.cancel : Icons.schedule),
        size: 46,
        color: color,
      ),
    );
  }

  Widget _row(String label, String value, {Color? valueColor}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 14, color: Theme.of(context).colorScheme.onSurfaceVariant),
          ),
          const Spacer(),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: valueColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}