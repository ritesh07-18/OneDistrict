import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:onedistrict/core/utils/error_message.dart';
import 'package:onedistrict/features/promotions/models/promo_models.dart';
import 'package:onedistrict/features/promotions/services/promo_service.dart';

/// Full coupon editor. Every field on `promo_coupons` plus the association
/// pickers (zones / tiers). Saved in one pass via [PromoService.saveCoupon].
class AdminCouponFormScreen extends StatefulWidget {
  final PromoCoupon? coupon;
  const AdminCouponFormScreen({super.key, this.coupon});

  @override
  State<AdminCouponFormScreen> createState() => _AdminCouponFormScreenState();
}

class _AdminCouponFormScreenState extends State<AdminCouponFormScreen> {
  static const List<String> _types = [
    'percent',
    'fixed',
    'free_delivery',
    'delivery_fixed',
    'delivery_percent',
    'tiered',
    'first_order',
    'flash',
  ];

  late PromoCoupon _c;
  final _formKey = GlobalKey<FormState>();
  bool _saving = false;
  bool _busyLinks = false;

  List<Map<String, dynamic>> _zones = [];
  final List<int> _zoneIds = [];

  @override
  void initState() {
    super.initState();
    _c = widget.coupon ?? const PromoCoupon(status: 'draft');
    _zoneIds
      ..clear()
      ..addAll(_c.zones.map((e) => e.zoneId));
    _loadOptions();
  }

  Future<void> _loadOptions() async {
    setState(() => _busyLinks = true);
    try {
      final zones = await PromoService.fetchZones();
      if (!mounted) return;
      _zones = zones;
    } catch (_) {
    } finally {
      if (mounted) setState(() => _busyLinks = false);
    }
  }

  Future<void> _pickZones() async {
    final selected = await showDialog<Set<int>>(
      context: context,
      builder: (ctx) => _MultiSelectDialog(
        title: 'Delivery Zones',
        options: _zones
            .map((z) => _Option(
                  id: (z['id'] as num).toInt(),
                  label: z['name']?.toString() ?? 'Zone',
                  sub: z['store_id'] == null ? 'Global' : 'Store #${z['store_id']}',
                ))
            .toList(),
        selected: _zoneIds.toSet(),
      ),
    );
    if (selected != null && mounted) {
      setState(() {
        _zoneIds
          ..clear()
          ..addAll(selected);
      });
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) {
      _toast('Please fix the highlighted fields.');
      return;
    }
    if (_c.couponType == 'tiered' && _c.tiers.isEmpty) {
      _toast('At least one tier is required for a tiered coupon.');
      return;
    }
    setState(() => _saving = true);
    try {
      final updated = _c.copyWith(
        zones: [
          for (final id in _zoneIds)
            PromoCouponZoneLink(zoneId: id, couponId: _c.id),
        ],
      );
      final id = await PromoService.saveCoupon(updated);
      if (!mounted) return;
      Navigator.pop(context, id > 0);
    } catch (e) {
      if (!mounted) return;
      _toast(userErrorMessage(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _toast(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(duration: const Duration(seconds: 3), content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Text(_c.isNew ? 'New Coupon' : 'Edit ${_c.code}'),
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              _section('BASICS'),
              _txt(
                'Code',
                initial: _c.code,
                validator: (v) => v == null || v.trim().isEmpty
                    ? 'Required'
                    : null,
                onChanged: (v) => _c = _c.copyWith(
                    code: v.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '')),
              ),
              _txt('Name', initial: _c.name,
                  onChanged: (v) => _c = _c.copyWith(name: v)),
              _txt('Description', initial: _c.description, maxLines: 2,
                  onChanged: (v) => _c = _c.copyWith(description: v)),
              _txt('Terms', initial: _c.terms, maxLines: 3,
                  onChanged: (v) => _c = _c.copyWith(terms: v)),
              _dd('Status', const ['draft', 'scheduled', 'active', 'paused'],
                  _c.status, (v) => _c = _c.copyWith(status: v)),
              _dd('Type', _types, _c.couponType,
                  (v) => _c = _c.copyWith(couponType: v)),
              if (_isPercentType)
                Column(children: [
                  _num('Value (%)', _c.value,
                      (v) => _c = _c.copyWith(value: v)),
                  _num('Max discount (₹)', _c.maxDiscount,
                      (v) => _c = _c.copyWith(maxDiscount: v)),
                ]),
              if (_c.couponType == 'fixed' ||
                  _c.couponType == 'first_order')
                _num('Value (₹)', _c.value, (v) => _c = _c.copyWith(value: v)),
              if (_c.couponType == 'delivery_fixed')
                _num('Delivery discount (₹)', _c.value,
                    (v) => _c = _c.copyWith(value: v)),
              if (_c.couponType == 'delivery_percent')
                _num('Delivery discount (%)', _c.value,
                    (v) => _c = _c.copyWith(value: v)),
              _num('Min cart value (₹)', _c.minCartValue,
                  (v) => _c = _c.copyWith(minCartValue: v)),
              _switch('First order only', _c.firstTimeOnly,
                  (v) => _c = _c.copyWith(firstTimeOnly: v)),
              _switch('New customers only', _c.newCustomersOnly,
                  (v) => _c = _c.copyWith(newCustomersOnly: v)),
              _switch('Auto apply (no code needed)', _c.autoApply,
                  (v) => _c = _c.copyWith(autoApply: v)),
              _switch('Suggest at checkout', _c.autoSuggest,
                  (v) => _c = _c.copyWith(autoSuggest: v)),

              _section('VALIDITY'),
              _date('Starts at', _c.startsAt,
                  (v) => _c = _c.copyWith(startsAt: v)),
              _date('Ends at', _c.endsAt, (v) => _c = _c.copyWith(endsAt: v)),
              _validDays(),

              _section('CUSTOMER RULES'),
              _num(
                  'Min prior orders (0 = any)',
                  _c.customerMinOrders.toDouble(),
                  (v) => _c = _c.copyWith(customerMinOrders: v.toInt())),
              _num('Min prior spend (₹)', _c.customerMinSpend,
                  (v) => _c = _c.copyWith(customerMinSpend: v)),

              _section('USAGE LIMITS'),
              _int('Total redemptions cap', _c.maxTotalRedemptions,
                  (v) => _c = _c.copyWith(maxTotalRedemptions: v)),
              _int('Per customer cap', _c.maxPerCustomer,
                  (v) => _c = _c.copyWith(maxPerCustomer: v)),

              _section('SCOPE & LINKS'),
              _LinkGroupTile(
                icon: Icons.map_outlined,
                label: 'Delivery zones',
                summary: _zoneIds.isEmpty
                    ? 'None selected'
                    : '${_zoneIds.length} selected',
                exclude: false,
                busy: _busyLinks,
                onToggleExclude: (_) {},
                onEdit: _pickZones,
              ),
              if (_c.couponType == 'tiered') _tiersEditor(),

              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton.icon(
                  onPressed: _saving ? null : _save,
                  icon: _saving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.save_outlined),
                  label: Text(_c.isNew ? 'Create Coupon' : 'Save Coupon'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2563EB),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  bool get _isPercentType =>
      _c.couponType == 'percent' || _c.couponType == 'flash';

  Widget _section(String title) => Padding(
        padding: const EdgeInsets.only(top: 18, bottom: 10),
        child: Text(
          title,
          style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.2,
              color: Color(0xFF2563EB)),
        ),
      );

  Widget _txt(String label,
      {String initial = '',
      int maxLines = 1,
      ValueChanged<String>? onChanged,
      String? Function(String?)? validator}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextFormField(
        initialValue: initial,
        maxLines: maxLines,
        validator: validator,
        onChanged: (v) {
          setState(() {});
          onChanged?.call(v);
        },
        style: const TextStyle(fontSize: 14),
        decoration: InputDecoration(
          labelText: label,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          isDense: true,
        ),
      ),
    );
  }

  Widget _num(String label, double value, ValueChanged<double> onChanged) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextFormField(
        initialValue: value == 0 ? '' : value.toStringAsFixed(0),
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [
          FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
        ],
        onChanged: (v) => onChanged(double.tryParse(v) ?? 0),
        style: const TextStyle(fontSize: 14),
        decoration: InputDecoration(
          labelText: label,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          isDense: true,
        ),
      ),
    );
  }

  Widget _int(String label, int? value, ValueChanged<int> onChanged) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextFormField(
        initialValue: value == null || value == 0 ? '' : '$value',
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        onChanged: (v) => onChanged(int.tryParse(v) ?? 0),
        style: const TextStyle(fontSize: 14),
        decoration: InputDecoration(
          labelText: label,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          isDense: true,
        ),
      ),
    );
  }

  Widget _dd(String label, List<String> options, String value,
      ValueChanged<String> onChanged) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: DropdownButtonFormField<String>(
        initialValue: value,
        decoration: InputDecoration(
          labelText: label,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          isDense: true,
        ),
        items: [
          for (final o in options)
            DropdownMenuItem(value: o, child: Text(o)),
        ],
        onChanged: (v) {
          if (v != null) onChanged(v);
        },
      ),
    );
  }

  Widget _date(String label, DateTime? value, ValueChanged<DateTime?> onChanged) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        onTap: () async {
          final picked = await showDatePicker(
            context: context,
            initialDate:
                value ?? DateTime.now().add(const Duration(days: 30)),
            firstDate: DateTime(2020),
            lastDate: DateTime(2035),
          );
          if (picked == null) return;
          if (!mounted) return;
          final time = await showTimePicker(
            context: context,
            initialTime: TimeOfDay.fromDateTime(value ?? DateTime.now()),
          );
          onChanged(DateTime(
              picked.year, picked.month, picked.day,
              time?.hour ?? 0, time?.minute ?? 0));
        },
        child: InputDecorator(
          decoration: InputDecoration(
            labelText: label,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            isDense: true,
          ),
          child: Text(
            value == null
                ? 'Not set'
                : '${value.day}/${value.month}/${value.year} '
                    '${value.hour.toString().padLeft(2, "0")}:'
                    '${value.minute.toString().padLeft(2, "0")}',
            style: const TextStyle(fontSize: 14),
          ),
        ),
      ),
    );
  }

  Widget _validDays() {
    const labels = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
    final selected = _c.validDays.toSet();
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Wrap(
        spacing: 8,
        runSpacing: 6,
        children: [
          for (var i = 0; i < 7; i++)
            ChoiceChip(
              label: Text(labels[i]),
              selected: selected.contains(i),
              onSelected: (on) => setState(() {
                final days = _c.validDays.toList();
                if (on) {
                  if (!days.contains(i)) days.add(i);
                } else {
                  days.remove(i);
                }
                _c = _c.copyWith(validDays: days);
              }),
            ),
        ],
      ),
    );
  }

  Widget _switch(String label, bool value, ValueChanged<bool> onChanged) {
    return SwitchListTile(
      title: Text(label, style: const TextStyle(fontSize: 14)),
      contentPadding: EdgeInsets.zero,
      dense: true,
      value: value,
      onChanged: (v) {
        setState(() => onChanged(v));
      },
    );
  }

  Widget _tiersEditor() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Text(
            'Tiers (min cart value → discount)',
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
          ),
        ),
        const SizedBox(height: 6),
        for (var i = 0; i < _c.tiers.length; i++) ...[
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                flex: 2,
                child: _num('Min cart (₹) — tier ${i + 1}',
                    _c.tiers[i].minValue, (v) {
                  final tiers = _c.tiers.toList();
                  tiers[i] = PromoCouponTier(
                      minValue: v,
                      tierType: tiers[i].tierType,
                      value: tiers[i].value);
                  _c = _c.copyWith(tiers: tiers);
                }),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _num(
                    _c.tiers[i].tierType == 'percent' ? '% off' : '₹ off',
                    _c.tiers[i].value, (v) {
                  final tiers = _c.tiers.toList();
                  tiers[i] = PromoCouponTier(
                      minValue: tiers[i].minValue,
                      tierType: tiers[i].tierType,
                      value: v);
                  _c = _c.copyWith(tiers: tiers);
                }),
              ),
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _c.tiers[i].tierType,
                  decoration: const InputDecoration(isDense: true),
                  items: const [
                    DropdownMenuItem(value: 'percent', child: Text('Percent')),
                    DropdownMenuItem(value: 'fixed', child: Text('Fixed')),
                  ],
                  onChanged: (v) {
                    if (v == null) return;
                    final tiers = _c.tiers.toList();
                    tiers[i] = PromoCouponTier(
                        minValue: tiers[i].minValue,
                        tierType: v,
                        value: tiers[i].value);
                    _c = _c.copyWith(tiers: tiers);
                  },
                ),
              ),
              IconButton(
                onPressed: () {
                  final tiers = _c.tiers.toList()..removeAt(i);
                  _c = _c.copyWith(tiers: tiers);
                  setState(() {});
                },
                icon: const Icon(Icons.remove_circle_outline,
                    color: Colors.red, size: 20),
              ),
            ],
          ),
          const SizedBox(height: 4),
        ],
        TextButton.icon(
          onPressed: () {
            final tiers = _c.tiers.toList()
              ..add(const PromoCouponTier(
                  minValue: 0, tierType: 'percent', value: 0));
            _c = _c.copyWith(tiers: tiers);
            setState(() {});
          },
          icon: const Icon(Icons.add),
          label: const Text('Add tier'),
        ),
      ],
    );
  }
}

class _LinkGroupTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String summary;
  final bool exclude;
  final bool busy;
  final ValueChanged<bool> onToggleExclude;
  final VoidCallback onEdit;

  const _LinkGroupTile({
    required this.icon,
    required this.label,
    required this.summary,
    required this.exclude,
    required this.busy,
    required this.onToggleExclude,
    required this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Icon(icon, size: 18, color: const Color(0xFF2563EB)),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      style: const TextStyle(
                          fontSize: 14, fontWeight: FontWeight.bold)),
                  Text(summary,
                      style:
                          const TextStyle(fontSize: 12, color: Colors.grey)),
                ],
              ),
            ),
            IconButton(
              onPressed: busy ? null : onEdit,
              icon: const Icon(Icons.edit_outlined, size: 20),
              tooltip: 'Pick',
            ),
          ],
        ),
      ),
    );
  }
}

class _Option {
  final int id;
  final String label;
  final String sub;
  const _Option({required this.id, required this.label, this.sub = ''});
}

class _MultiSelectDialog extends StatefulWidget {
  final String title;
  final List<_Option> options;
  final Set<int> selected;
  const _MultiSelectDialog({
    required this.title,
    required this.options,
    required this.selected,
  });

  @override
  State<_MultiSelectDialog> createState() => _MultiSelectDialogState();
}

class _MultiSelectDialogState extends State<_MultiSelectDialog> {
  late final Set<int> _selected = Set.of(widget.selected);
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final filtered = widget.options
        .where((o) => o.label.toLowerCase().contains(_query.toLowerCase()))
        .toList();
    return AlertDialog(
      title: Text(widget.title),
      contentPadding: const EdgeInsets.fromLTRB(8, 12, 8, 0),
      content: SizedBox(
        width: 420,
        height: 360,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: TextField(
                onChanged: (v) => setState(() => _query = v),
                decoration: const InputDecoration(
                  hintText: 'Search…',
                  prefixIcon: Icon(Icons.search),
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: filtered.isEmpty
                  ? const Center(child: Text('Nothing matches'))
                  : ListView.builder(
                      itemCount: filtered.length,
                      itemBuilder: (context, i) {
                        final o = filtered[i];
                        return CheckboxListTile(
                          value: _selected.contains(o.id),
                          dense: true,
                          title: Text(o.label,
                              style: const TextStyle(fontSize: 14)),
                          subtitle: o.sub.isEmpty
                              ? null
                              : Text(o.sub,
                                  style: const TextStyle(
                                      fontSize: 11, color: Colors.grey)),
                          onChanged: (on) => setState(() {
                            if (on == true) {
                              _selected.add(o.id);
                            } else {
                              _selected.remove(o.id);
                            }
                          }),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, null),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, _selected),
          child: Text('Done (${_selected.length})',
              style: const TextStyle(fontWeight: FontWeight.bold)),
        ),
      ],
    );
  }
}
