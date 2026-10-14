import 'package:flutter/material.dart';
import 'package:onedistrict/core/theme/app_colors.dart';
import 'package:onedistrict/features/events/models/event_models.dart';
import 'package:onedistrict/features/events/widgets/event_widgets.dart';
import 'package:onedistrict/features/events/screens/customer_details_screen.dart';

/// Multi-ticket-type quantity selector. Fully data-driven — ticket types &
/// prices come from Supabase, never from code.
class TicketSelectionScreen extends StatefulWidget {
  final Event event;
  final List<EventTicketType> ticketTypes;
  final EventPaymentSettings paymentSettings;

  const TicketSelectionScreen({
    super.key,
    required this.event,
    required this.ticketTypes,
    required this.paymentSettings,
  });

  @override
  State<TicketSelectionScreen> createState() => _TicketSelectionScreenState();
}

class _TicketSelectionScreenState extends State<TicketSelectionScreen> {
  late final Map<String, int> _qty = {
    for (final t in widget.ticketTypes) t.id: 0,
  };

  int get _totalTickets =>
      _qty.values.fold(0, (sum, q) => sum + q);

  double get _totalAmount {
    double total = 0;
    for (final t in widget.ticketTypes) {
      total += (_qty[t.id] ?? 0) * t.price;
    }
    return total;
  }

  void _set(String id, int value) {
    final tt = widget.ticketTypes.firstWhere((t) => t.id == id);
    final maxPerType = tt.available.clamp(0, tt.maxPerOrder);
    final remainingForEvent = widget.event.maxTicketsPerOrder - (_totalTickets - (_qty[id] ?? 0));
    var clamped = value.clamp(0, maxPerType);
    if (clamped > remainingForEvent) clamped = remainingForEvent;
    setState(() => _qty[id] = clamped);
  }

  void _continue() {
    if (_totalTickets <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(duration: Duration(seconds: 3), content: Text('Please select at least one ticket.')),
      );
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CustomerDetailsScreen(
          event: widget.event,
          ticketTypes: widget.ticketTypes,
          quantities: Map.of(_qty),
          paymentSettings: widget.paymentSettings,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Select Tickets')),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  widget.event.name,
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 4),
                Text(
                  '${widget.event.venueDisplay} · ${formatEventDate(widget.event.eventDate)} ${formatTime(widget.event.startTime)}',
                  style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
                ),
                const SizedBox(height: 20),
                const Text(
                  'SELECT TICKETS',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, letterSpacing: 1.2, color: AppColors.primary),
                ),
                const SizedBox(height: 12),
                for (final tt in widget.ticketTypes)
                  _TicketTypeCard(
                    tt: tt,
                    qty: _qty[tt.id] ?? 0,
                    onChanged: (v) => _set(tt.id, v),
                  ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: scheme.primaryContainer.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.format_list_numbered, color: AppColors.primary),
                      const SizedBox(width: 10),
                      Text(
                        'Total Tickets: $_totalTickets',
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                      ),
                      const Spacer(),
                      Text(
                        formatINR(_totalAmount),
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          color: AppColors.primary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHighest.withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.verified_user_outlined, size: 16, color: scheme.onSurfaceVariant),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Maximum ${widget.event.maxTicketsPerOrder} tickets per order. No single ticket type beyond its per-order limit.',
                          style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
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
                  onPressed: _continue,
                  icon: const Icon(Icons.arrow_forward),
                  label: Text(
                    'Continue   ·   ${formatINR(_totalAmount)}',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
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

class _TicketTypeCard extends StatelessWidget {
  final EventTicketType tt;
  final int qty;
  final ValueChanged<int> onChanged;

  const _TicketTypeCard({required this.tt, required this.qty, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final available = tt.available;
    final maxQty = tt.totalQuantity <= 0 ? tt.maxPerOrder : available.clamp(0, tt.maxPerOrder);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tt.name,
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                      ),
                      if (tt.ageRule.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          tt.ageRule,
                          style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
                        ),
                      ],
                      if (tt.description.isNotEmpty && tt.ageRule != tt.description) ...[
                        const SizedBox(height: 3),
                        Text(
                          tt.description,
                          style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
                        ),
                      ],
                    ],
                  ),
                ),
                Text(
                  formatINR(tt.price),
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                    color: AppColors.primary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: tt.totalQuantity > 0
                      ? Text(
                          '$available left available',
                          style: TextStyle(
                            fontSize: 12,
                            color: available == 0
                                ? AppColors.statusCancelled(context)
                                : scheme.onSurfaceVariant,
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
                if (maxQty <= 0)
                  const Text(
                    'Sold out',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  )
                else
                  QuantityStepper(
                    value: qty,
                    min: 0,
                    max: maxQty,
                    onChanged: onChanged,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}