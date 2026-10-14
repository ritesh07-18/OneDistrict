import 'package:flutter/material.dart';
import 'package:onedistrict/core/widgets/one_district_shimmer_skeleton.dart';
import 'package:onedistrict/core/theme/app_colors.dart';
import 'package:onedistrict/features/events/models/event_models.dart';
import 'package:onedistrict/features/events/services/event_service.dart';
import 'package:onedistrict/features/events/widgets/event_widgets.dart';
import 'package:onedistrict/features/events/admin/admin_bookings_screen.dart';
import 'package:onedistrict/features/events/admin/admin_tickets_screen.dart';
import 'package:onedistrict/features/events/admin/ticket_type_edit_sheet.dart';

/// Admin: single event workspace — ticket types CRUD, payment settings and
/// shortcuts to its bookings/tickets.
class AdminEventDetailScreen extends StatefulWidget {
  final String eventId;

  const AdminEventDetailScreen({super.key, required this.eventId});

  @override
  State<AdminEventDetailScreen> createState() => _AdminEventDetailScreenState();
}

class _AdminEventDetailScreenState extends State<AdminEventDetailScreen> {
  Event? _event;
  List<EventTicketType> _ticketTypes = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final results = await Future.wait([
        EventService.fetchEvent(widget.eventId),
        EventService.fetchAllTicketTypes(widget.eventId),
      ]);
      if (!mounted) return;
      setState(() {
        _event = results[0] as Event;
        _ticketTypes = (results[1] as List<dynamic>).cast<EventTicketType>();
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(duration: Duration(seconds: 3), content: Text('Could not load event details.')),
      );
    }
  }

  Future<void> _openTicketTypeForm({EventTicketType? tt}) async {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => TicketTypeEditSheet(
        eventId: widget.eventId,
        existing: tt,
        onSaved: _load,
      ),
    );
  }

  Future<void> _changePrice(EventTicketType tt) async {
    final controller = TextEditingController(text: tt.price.toStringAsFixed(2));
    final formKey = GlobalKey<FormState>();
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Change ticket price'),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: controller,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'New price (₹)',
              prefixIcon: Icon(Icons.currency_rupee),
            ),
            validator: (v) {
              final d = double.tryParse((v ?? '').trim());
              return (d == null || d < 0) ? 'Enter a valid price' : null;
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) Navigator.pop(ctx, true);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (saved != true) return;
    final price = double.tryParse(controller.text.trim());
    if (price == null) return;
    try {
      await EventService.changeTicketTypePrice(tt, price);
      if (!mounted) return;
      _load();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(duration: Duration(seconds: 3), content: Text('Price updated.')),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(duration: Duration(seconds: 3), content: Text('Could not update the price.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final event = _event;
    return Scaffold(
      appBar: AppBar(title: const Text('Event Settings')),
      body: _loading
          ? OneDistrictShimmerSkeleton.list()
          : event == null
              ? const Center(child: Text('Event not found.'))
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(16),
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              event.name,
                              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
                            ),
                          ),
                          StatusChip(status: event.status),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${event.eventCode}  ·  ${event.eventDate != null ? formatEventDate(event.eventDate!, withYear: true) : 'Date TBD'}'
                        '${event.startTime != null ? '  ·  ${formatTime(event.startTime)}' : ''}',
                        style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          OutlinedButton.icon(
                            onPressed: () => Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => AdminBookingsScreen(eventId: widget.eventId)),
                            ),
                            icon: const Icon(Icons.receipt_long),
                            label: const Text('Bookings'),
                          ),
                          const SizedBox(width: 8),
                          OutlinedButton.icon(
                            onPressed: () => Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => AdminTicketsScreen(eventId: widget.eventId)),
                            ),
                            icon: const Icon(Icons.confirmation_number),
                            label: const Text('Tickets'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      _sectionTitle('TICKET TYPES'),
                      const SizedBox(height: 8),
                      if (_ticketTypes.isEmpty)
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: scheme.surfaceContainerHighest.withValues(alpha: 0.4),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Text('No ticket types yet. Add one to start selling.'),
                        )
                      else
                        for (final tt in _ticketTypes) _ticketTypeCard(tt),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: () => _openTicketTypeForm(),
                        icon: const Icon(Icons.add),
                        label: const Text('Add Ticket Type'),
                      ),
                      const SizedBox(height: 22),
                      _sectionTitle('PAYMENTS'),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: scheme.surfaceContainerHighest.withValues(alpha: 0.4),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(Icons.shield_outlined, color: AppColors.primary, size: 20),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Razorpay payment gateway',
                                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'All payments for this event go through Razorpay '
                                    '(UPI, cards, netbanking & wallets). No other payment '
                                    'method is accepted and bookings are confirmed '
                                    'automatically after a successful payment.',
                                    style: TextStyle(fontSize: 12.5, height: 1.4, color: scheme.onSurfaceVariant),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                    ],
                  ),
                ),
    );
  }

  Widget _sectionTitle(String label) {
    return Text(
      label,
      style: const TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w800,
        letterSpacing: 1,
        color: AppColors.primary,
      ),
    );
  }

  Widget _ticketTypeCard(EventTicketType tt) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: Icon(Icons.sell_outlined, color: tt.active ? AppColors.success : scheme.onSurfaceVariant),
        title: Text(tt.name, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Flexible(
                  child: Text(tt.active
                      ? '${formatINR(tt.price)} · sold ${tt.soldQuantity}/${tt.totalQuantity <= 0 ? '∞' : tt.totalQuantity}'
                      : 'Inactive'),
                ),
                const SizedBox(width: 6),
                InkWell(
                  onTap: () => _changePrice(tt),
                  borderRadius: BorderRadius.circular(6),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.edit, size: 12, color: AppColors.primary),
                        const SizedBox(width: 2),
                        Text(
                          'Change price',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            Text('Max ${tt.maxPerOrder} per order', style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant)),
          ],
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: tt.active ? 'Pause sales' : 'Resume sales',
              onPressed: () async {
                try {
                  await EventService.setTicketTypeStatus(tt.id, !tt.active);
                  _load();
                } catch (_) {}
              },
              icon: Icon(
                tt.active ? Icons.pause_circle_outline : Icons.play_circle_outline,
                color: tt.active ? AppColors.warning : AppColors.success,
              ),
            ),
            IconButton(
              tooltip: 'Edit',
              onPressed: () => _openTicketTypeForm(tt: tt),
              icon: const Icon(Icons.edit_outlined, size: 20),
            ),
            IconButton(
              tooltip: 'Delete',
              onPressed: () async {
                try {
                  await EventService.deleteTicketType(tt.id);
                  _load();
                } on EventException catch (e) {
                  if (!mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(duration: const Duration(seconds: 3), 
                    content: Text(e.code == 'TICKET_TYPE_HAS_SOLD'
                        ? 'This type has sold tickets and cannot be deleted. Pause it instead.'
                        : 'Could not delete.'),
                  ));
                }
              },
              icon: const Icon(Icons.delete_outline, size: 20, color: AppColors.danger),
            ),
          ],
        ),
      ),
    );
  }
}