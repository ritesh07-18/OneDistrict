import 'package:flutter/material.dart';
import 'package:onedistrict/core/theme/app_colors.dart';
import 'package:onedistrict/core/widgets/one_district_three_dot_loader.dart';
import 'package:onedistrict/features/events/models/event_models.dart';
import 'package:onedistrict/features/events/services/event_service.dart';
import 'package:onedistrict/features/events/screens/payment_screen.dart';

/// Order summary shown before payment. The booking is created server-side
/// here (atomic inventory reservation) and only then does the user move to
/// the payment screen.
class BookingSummaryScreen extends StatefulWidget {
  final Event event;
  final List<EventTicketType> ticketTypes;
  final Map<String, int> quantities;
  final EventPaymentSettings paymentSettings;
  final String customerName;
  final String mobile;
  final String email;

  const BookingSummaryScreen({
    super.key,
    required this.event,
    required this.ticketTypes,
    required this.quantities,
    required this.paymentSettings,
    required this.customerName,
    required this.mobile,
    required this.email,
  });

  @override
  State<BookingSummaryScreen> createState() => _BookingSummaryScreenState();
}

class _BookingSummaryScreenState extends State<BookingSummaryScreen> {
  bool _creating = false;

  List<EventTicketType> get _selectedTypes =>
      widget.ticketTypes.where((t) => (widget.quantities[t.id] ?? 0) > 0).toList();

  int get _totalTickets =>
      widget.quantities.values.fold(0, (sum, q) => sum + q);

  double get _totalAmount {
    double t = 0;
    for (final tt in _selectedTypes) {
      t += (widget.quantities[tt.id] ?? 0) * tt.price;
    }
    return t;
  }

  Future<void> _proceed() async {
    setState(() => _creating = true);
    try {
      final booking = await EventService.createBooking(
        eventId: widget.event.id,
        customerName: widget.customerName,
        mobile: widget.mobile,
        email: widget.email,
        paymentMethod: 'gateway',
        quantities: widget.quantities,
      );
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => PaymentScreen(
            booking: booking,
            event: widget.event,
            paymentSettings: widget.paymentSettings,
          ),
        ),
      );
    } on EventException catch (e) {
      if (!mounted) return;
      setState(() => _creating = false);
      _showBookingError(e.code);
    } catch (_) {
      if (!mounted) return;
      setState(() => _creating = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(duration: Duration(seconds: 3), content: Text('Could not create your booking. Please check your connection and try again.')),
      );
    }
  }

  void _showBookingError(String code) {
    String msg;
    switch (code) {
      case 'LOGIN_REQUIRED':
        msg = 'Please login again to continue.';
      case 'EVENT_NOT_AVAILABLE':
        msg = 'This event is no longer available for booking.';
      case 'SOLD_OUT':
        msg = 'Sorry, tickets just sold out. Please try a different quantity.';
      case 'MAX_PER_ORDER':
      case 'MAX_TICKETS_PER_ORDER':
        msg = 'The selected quantity exceeds the per-order limit for this event.';
      case 'TICKET_TYPE_UNAVAILABLE':
        msg = 'One of the selected ticket types is no longer available.';
      case 'NO_TICKETS_SELECTED':
        msg = 'No tickets were selected.';
      default:
        msg = 'Could not create your booking. Please try again.';
    }
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(duration: const Duration(seconds: 3), content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final event = widget.event;
    return Scaffold(
      appBar: AppBar(title: const Text('Order Summary')),
      body: _creating
          ? const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  OneDistrictThreeDotLoader(),
                  SizedBox(height: 16),
                  Text('Reserving your tickets…'),
                ],
              ),
            )
          : Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      _section('CUSTOMER'),
                      _kv('Name', widget.customerName, Icons.person_outline),
                      _kv('Mobile', widget.mobile, Icons.phone_outlined),
                      if (widget.email.isNotEmpty)
                        _kv('Email', widget.email, Icons.mail_outline),
                      const SizedBox(height: 18),
                      _section('EVENT'),
                      _kv('Event', event.name, Icons.event),
                      _kv('Venue', event.venueDisplay, Icons.location_on),
                      if (event.eventDate != null)
                        _kv('Date', formatEventDate(event.eventDate!), Icons.calendar_month),
                      if (event.startTime != null)
                        _kv('Time', formatTime(event.startTime), Icons.schedule),
                      const SizedBox(height: 18),
                      _section('TICKETS'),
                      for (final tt in _selectedTypes)
                        _ticketLine(tt),
                      const Divider(height: 26),
                      Row(
                        children: [
                          const Text(
                            'Total Tickets',
                            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                          ),
                          const Spacer(),
                          Text(
                            '$_totalTickets',
                            key: const ValueKey('total_tickets'),
                            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          const Text(
                            'Total Amount',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                          ),
                          const Spacer(),
                          Text(
                            formatINR(_totalAmount),
                            key: const ValueKey('total_amount'),
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w900,
                              color: AppColors.primary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: scheme.surfaceContainerHighest.withValues(alpha: 0.4),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.lock_outline, size: 16, color: scheme.onSurfaceVariant),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Your booking is confirmed automatically once your Razorpay payment succeeds.',
                                style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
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
                        onPressed: _proceed,
                        icon: const Icon(Icons.payment),
                        label: const Text(
                          'PROCEED TO PAYMENT',
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, letterSpacing: 0.4),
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

  Widget _section(String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.1,
          color: AppColors.primary,
        ),
      ),
    );
  }

  Widget _kv(String label, String value, IconData icon) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(icon, size: 17, color: Theme.of(context).colorScheme.onSurfaceVariant),
          const SizedBox(width: 10),
          SizedBox(
            width: 86,
            child: Text(
              label,
              style: TextStyle(fontSize: 14, color: Theme.of(context).colorScheme.onSurfaceVariant),
            ),
          ),
          Expanded(
            child: Text(value, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  Widget _ticketLine(EventTicketType tt) {
    final q = widget.quantities[tt.id] ?? 0;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              '${tt.name} × $q',
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
          ),
          Text(
            formatINR(tt.price * q),
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }
}