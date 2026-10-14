import 'package:flutter/material.dart';
import 'package:onedistrict/core/widgets/one_district_three_dot_loader.dart';
import 'package:onedistrict/features/events/models/event_models.dart';
import 'package:onedistrict/features/events/services/event_service.dart';

/// Shared admin bottom-sheet for creating / editing a ticket type.
///
/// Every field the customer sees is editable here — name, description, price,
/// age rule, stock, per-order limit and sort order — so admin never has to ask
/// a developer to add or tweak a ticket category. Used both from the event
/// detail screen and the event edit form.
class TicketTypeEditSheet extends StatefulWidget {
  final String eventId;
  final EventTicketType? existing;
  final VoidCallback onSaved;

  const TicketTypeEditSheet({
    super.key,
    required this.eventId,
    this.existing,
    required this.onSaved,
  });

  @override
  State<TicketTypeEditSheet> createState() => _TicketTypeEditSheetState();
}

class _TicketTypeEditSheetState extends State<TicketTypeEditSheet> {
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
        const SnackBar(duration: Duration(seconds: 3), content: Text('Could not save ticket type.')),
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
                      ? const SizedBox(width: 18, height: 18, child: OneDistrictThreeDotLoader(color: Colors.white))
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