import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../models/event_models.dart';
import '../services/event_service.dart';
import '../widgets/event_widgets.dart';
import 'admin_bookings_screen.dart';
import 'admin_tickets_screen.dart';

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
  EventPaymentSettings _paymentSettings = EventPaymentSettings.fromMap(null);
  bool _loading = true;

  // payment form controllers
  late final TextEditingController _upiId;
  late final TextEditingController _upiQr;
  late final TextEditingController _bank;
  late final TextEditingController _instructions;
  late final TextEditingController _currency;
  bool _gatewayEnabled = false;
  bool _savingPayment = false;

  @override
  void initState() {
    super.initState();
    _upiId = TextEditingController();
    _upiQr = TextEditingController();
    _bank = TextEditingController();
    _instructions = TextEditingController();
    _currency = TextEditingController(text: 'INR');
    _load();
  }

  @override
  void dispose() {
    _upiId.dispose();
    _upiQr.dispose();
    _bank.dispose();
    _instructions.dispose();
    _currency.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final results = await Future.wait([
        EventService.fetchEvent(widget.eventId),
        EventService.fetchAllTicketTypes(widget.eventId),
        EventService.fetchPaymentSettings(widget.eventId),
      ]);
      if (!mounted) return;
      setState(() {
        _event = results[0] as Event;
        _ticketTypes = (results[1] as List<dynamic>).cast<EventTicketType>();
        _paymentSettings = results[2] as EventPaymentSettings;
        _syncPaymentForm(_paymentSettings);
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not load event details.')),
      );
    }
  }

void _syncPaymentForm(EventPaymentSettings ps) {
    _upiId.text = ps.upiId;
    _upiQr.text = ps.upiQrImage;
    _bank.text = ps.bankDetails;
    _instructions.text = ps.instructions;
    _gatewayEnabled = ps.gatewayEnabled;
  }

  Future<void> _savePaymentSettings() async {
    if (_event == null) return;
    setState(() => _savingPayment = true);
    try {
      await EventService.savePaymentSettings(
        eventId: widget.eventId,
        paymentMethod: _gatewayEnabled ? 'gateway' : 'manual',
        upiId: _upiId.text.trim(),
        upiQrImage: _upiQr.text.trim(),
        bankDetails: _bank.text.trim(),
        instructions: _instructions.text.trim(),
        gatewayEnabled: _gatewayEnabled,
        gatewayProvider: _gatewayEnabled ? 'razorpay' : '',
        gatewayMerchantId: '',
      );
      if (!mounted) return;
      setState(() => _savingPayment = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Payment settings saved.')),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _savingPayment = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not save payment settings.')),
      );
    }
  }

  Future<void> _openTicketTypeForm({EventTicketType? tt}) async {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => _TicketTypeSheet(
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
        const SnackBar(content: Text('Price updated.')),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not update the price.')),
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
          ? const Center(child: CircularProgressIndicator())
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
                      _sectionTitle('PAYMENT SETTINGS'),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _upiId,
                        decoration: const InputDecoration(labelText: 'UPI ID', prefixIcon: Icon(Icons.qr_code)),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _upiQr,
                        decoration: const InputDecoration(
                          labelText: 'UPI QR image URL',
                          helperText: 'Upload a QR image and paste its public URL.',
                          prefixIcon: Icon(Icons.image_outlined),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _bank,
                        maxLines: 2,
                        decoration: const InputDecoration(labelText: 'Bank details (optional)', prefixIcon: Icon(Icons.account_balance)),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _instructions,
                        maxLines: 2,
                        decoration: const InputDecoration(labelText: 'Instructions shown on payment screen', prefixIcon: Icon(Icons.info_outline)),
                      ),
                      const SizedBox(height: 12),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Accept Razorpay payments'),
                        subtitle: const Text('Booking checkout opens the Razorpay gateway. Bookings auto-confirm on successful payment.'),
                        value: _gatewayEnabled,
                        onChanged: (v) => setState(() => _gatewayEnabled = v),
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        height: 50,
                        child: FilledButton.icon(
                          onPressed: _savingPayment ? null : _savePaymentSettings,
                          icon: _savingPayment
                              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                              : const Icon(Icons.save_outlined),
                          label: Text(_savingPayment ? 'Saving…' : 'SAVE PAYMENT SETTINGS'),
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
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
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

class _TicketTypeSheet extends StatefulWidget {
  final String eventId;
  final EventTicketType? existing;
  final VoidCallback onSaved;

  const _TicketTypeSheet({required this.eventId, this.existing, required this.onSaved});

  @override
  State<_TicketTypeSheet> createState() => _TicketTypeSheetState();
}

class _TicketTypeSheetState extends State<_TicketTypeSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _desc;
  late final TextEditingController _price;
  late final TextEditingController _ageRule;
  late final TextEditingController _totalQty;
  late final TextEditingController _maxPerOrder;
  late final TextEditingController _sortOrder;
  late bool _active;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final tt = widget.existing;
    _name = TextEditingController(text: tt?.name ?? '');
    _desc = TextEditingController(text: tt?.description ?? '');
    _price = TextEditingController(text: tt == null ? '' : tt.price.toStringAsFixed(2));
    _ageRule = TextEditingController(text: tt?.ageRule ?? '');
    _totalQty = TextEditingController(text: tt == null ? '' : '${tt.totalQuantity}');
    _maxPerOrder = TextEditingController(text: tt == null ? '5' : '${tt.maxPerOrder}');
    _sortOrder = TextEditingController(text: tt == null ? '0' : '${tt.sortOrder}');
    _active = tt?.active ?? true;
  }

  @override
  void dispose() {
    _name.dispose();
    _desc.dispose();
    _price.dispose();
    _ageRule.dispose();
    _totalQty.dispose();
    _maxPerOrder.dispose();
    _sortOrder.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await EventService.saveTicketType(
        ticketTypeId: widget.existing?.id,
        eventId: widget.eventId,
        name: _name.text.trim(),
        description: _desc.text.trim(),
        price: double.tryParse(_price.text.trim()) ?? 0,
        ageRule: _ageRule.text.trim(),
        totalQuantity: int.tryParse(_totalQty.text.trim()) ?? 0,
        maxPerOrder: int.tryParse(_maxPerOrder.text.trim()) ?? 5,
        active: _active,
        sortOrder: int.tryParse(_sortOrder.text.trim()) ?? 0,
      );
      if (!mounted) return;
      Navigator.pop(context);
      widget.onSaved();
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not save ticket type.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.existing == null ? 'Add Ticket Type' : 'Edit Ticket Type',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Name *'),
                validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _desc,
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'Description'),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _price,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Price (₹) *', prefixIcon: Icon(Icons.currency_rupee)),
                      validator: (v) {
                        final d = double.tryParse((v ?? '').trim());
                        return (d == null || d < 0) ? 'Valid price' : null;
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextFormField(
                      controller: _totalQty,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Total qty (0 = ∞)',
                        prefixIcon: Icon(Icons.numbers),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _ageRule,
                decoration: const InputDecoration(labelText: 'Age rule (e.g. Kids 10 & under)'),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _maxPerOrder,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Max per order'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextFormField(
                      controller: _sortOrder,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Sort order'),
                    ),
                  ),
                ],
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Active (available for booking)'),
                value: _active,
                onChanged: (v) => setState(() => _active = v),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: FilledButton.icon(
                  onPressed: _saving ? null : _save,
                  icon: _saving
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.save_outlined),
                  label: Text(_saving ? 'Saving…' : 'SAVE'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}