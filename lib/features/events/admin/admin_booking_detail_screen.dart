import 'package:flutter/material.dart';
import 'package:onedistrict/core/widgets/one_district_shimmer_skeleton.dart';
import 'package:onedistrict/core/widgets/one_district_three_dot_loader.dart';
import 'package:onedistrict/core/theme/app_colors.dart';
import 'package:onedistrict/features/events/models/event_models.dart';
import 'package:onedistrict/features/events/services/event_service.dart';
import 'package:onedistrict/features/events/widgets/event_widgets.dart';

/// Admin: booking detail + one-tap actions. Data-driven — every status is
/// read from Supabase, never assumed in the UI.
class AdminBookingDetailScreen extends StatefulWidget {
  final String bookingId;

  const AdminBookingDetailScreen({super.key, required this.bookingId});

  @override
  State<AdminBookingDetailScreen> createState() => _AdminBookingDetailScreenState();
}

class _AdminBookingDetailScreenState extends State<AdminBookingDetailScreen> {
  Booking? _booking;
  bool _loading = true;
  bool _actionBusy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _actionBusy = false;
    });
    try {
      final b = await EventService.fetchBooking(widget.bookingId);
      if (!mounted) return;
      setState(() {
        _booking = b;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(duration: Duration(seconds: 3), content: Text('Could not load booking.')),
      );
    }
  }

  Future<void> _verifyAndConfirm() async {
    setState(() => _actionBusy = true);
    try {
      await EventService.confirmBooking(bookingId: widget.bookingId, verifyPayment: true, confirm: true);
      _load();
    } catch (_) {
      if (!mounted) return;
      setState(() => _actionBusy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(duration: Duration(seconds: 3), content: Text('Could not confirm booking.')),
      );
    }
  }

  Future<void> _confirmOnly() async {
    setState(() => _actionBusy = true);
    try {
      await EventService.confirmBooking(bookingId: widget.bookingId, verifyPayment: false, confirm: true);
      _load();
    } catch (_) {
      if (!mounted) return;
      setState(() => _actionBusy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(duration: Duration(seconds: 3), content: Text('Could not confirm booking.')),
      );
    }
  }

  Future<void> _verifyOnly() async {
    setState(() => _actionBusy = true);
    try {
      await EventService.confirmBooking(bookingId: widget.bookingId, verifyPayment: true, confirm: false);
      _load();
    } catch (_) {
      if (!mounted) return;
      setState(() => _actionBusy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(duration: Duration(seconds: 3), content: Text('Could not update payment status.')),
      );
    }
  }

  Future<void> _cancel() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancel booking?'),
        content: const Text('This will cancel all tickets in this booking and free inventory.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('No')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Cancel Booking'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _actionBusy = true);
    try {
      await EventService.cancelBooking(widget.bookingId);
      _load();
    } catch (_) {
      if (!mounted) return;
      setState(() => _actionBusy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(duration: Duration(seconds: 3), content: Text('Could not cancel booking.')),
      );
    }
  }

  Future<void> _refund() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Mark as refunded?'),
        content: const Text('All tickets will be marked refunded and inventory freed.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('No')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.info),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Refund'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _actionBusy = true);
    try {
      await EventService.refundBooking(widget.bookingId);
      _load();
    } catch (_) {
      if (!mounted) return;
      setState(() => _actionBusy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(duration: Duration(seconds: 3), content: Text('Could not mark as refunded.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final b = _booking;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Booking Detail'),
        actions: [
          IconButton(onPressed: _load, icon: const Icon(Icons.refresh)),
        ],
      ),
      body: _loading
          ? OneDistrictShimmerSkeleton.list()
          : b == null
              ? const Center(child: Text('Booking not found.'))
              : Column(
                  children: [
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.all(16),
                        children: [
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Text(b.bookingNo, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                                      const SizedBox(width: 10),
                                      StatusChip(status: b.bookingStatus),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  _row('Customer', '${b.customerName}  ·  ${maskMobile(b.mobile)}'),
                                  _row('Email', b.email.isEmpty ? '—' : b.email),
                                  _row('Total', '${b.totalTickets} tickets  ·  ${formatINR(b.totalAmount)}'),
                                  _row('Payment', b.paymentStatus),
                                  if (b.createdAt != null)
                                    _row('Created', formatDateTime(b.createdAt)),
                                  if (b.paymentRef.isNotEmpty)
                                    _row('Payment ref', b.paymentRef),
                                ],
                              ),
                            ),
                          ),
                          if (b.tickets.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            const Text('Tickets', style: TextStyle(fontWeight: FontWeight.w800)),
                            const SizedBox(height: 6),
                            for (final t in b.tickets)
                              Card(
                                margin: const EdgeInsets.only(bottom: 6),
                                child: ListTile(
                                  dense: true,
                                  leading: Icon(
                                    t.ticketStatus == 'active'
                                        ? Icons.check_circle
                                        : (t.ticketStatus == 'used' ? Icons.how_to_reg : Icons.cancel),
                                    color: t.ticketStatus == 'active'
                                        ? AppColors.success
                                        : (t.ticketStatus == 'used' ? AppColors.info : AppColors.danger),
                                    size: 20,
                                  ),
                                  title: Text(t.ticketNo, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                                  subtitle: Text(t.ticketTypeName, style: const TextStyle(fontSize: 12)),
                                  trailing: StatusChip(status: t.ticketStatus),
                                ),
                              ),
                          ],
                          if (_actionBusy)
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 10),
                              child: Center(child: OneDistrictThreeDotLoader()),
                            ),
                        ],
                      ),
                    ),
                    SafeArea(
                      top: false,
                      child: _actionButtons(b),
                    ),
                  ],
                ),
    );
  }

  Widget _row(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          SizedBox(
            width: 85,
            child: Text(label, style: TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.onSurfaceVariant)),
          ),
          Expanded(
            child: Text(value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  Widget _actionButtons(Booking b) {
    final pending = b.bookingStatus == 'pending';
    final hasSubmittedPayment = b.paymentStatus == 'submitted';
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.06), blurRadius: 8, offset: const Offset(0, -2))],
      ),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          if (pending && hasSubmittedPayment)
            FilledButton.icon(
              onPressed: _actionBusy ? null : _verifyAndConfirm,
              icon: const Icon(Icons.check_circle_outline),
              label: const Text('Verify & Confirm'),
              style: FilledButton.styleFrom(backgroundColor: AppColors.success),
            ),
          if (pending && !hasSubmittedPayment)
            FilledButton.icon(
              onPressed: _actionBusy ? null : _confirmOnly,
              icon: const Icon(Icons.check_circle_outline),
              label: const Text('Confirm anyway'),
            ),
          if (hasSubmittedPayment && !pending)
            OutlinedButton.icon(
              onPressed: _actionBusy ? null : _verifyOnly,
              icon: const Icon(Icons.verified),
              label: const Text('Verify payment'),
            ),
          if (b.bookingStatus != 'cancelled')
            OutlinedButton.icon(
              onPressed: _actionBusy ? null : _cancel,
              icon: const Icon(Icons.cancel_outlined),
              style: OutlinedButton.styleFrom(foregroundColor: AppColors.danger),
              label: const Text('Cancel'),
            ),
          if (b.bookingStatus != 'completed' && b.bookingStatus != 'cancelled')
            OutlinedButton.icon(
              onPressed: _actionBusy ? null : _refund,
              icon: const Icon(Icons.money_off),
              style: OutlinedButton.styleFrom(foregroundColor: AppColors.info),
              label: const Text('Refund'),
            ),
        ],
      ),
    );
  }
}