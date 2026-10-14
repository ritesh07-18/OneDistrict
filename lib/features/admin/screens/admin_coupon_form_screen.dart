import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:onedistrict/core/utils/error_message.dart';
import 'package:onedistrict/features/grocery/models/grocery_models.dart';
import 'package:onedistrict/features/grocery/services/grocery_service.dart';
import 'package:onedistrict/features/promotions/models/promo_models.dart';
import 'package:onedistrict/features/promotions/services/promo_service.dart';

/// Full coupon editor. Every field on `promo_coupons` plus the association
/// pickers (products / categories / brands / zones / tiers). Rows are saved in
/// one pass via [PromoService.saveCoupon], which swaps the association tables.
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
    'product_percent',
    'product_fixed',
    'category_percent',
    'brand_percent',
    'free_delivery',
    'delivery_fixed',
    'delivery_percent',
    'bxgy_free',
    'tiered',
    'first_order',
    'flash',
  ];

  late PromoCoupon _c;
  final _formKey = GlobalKey<FormState>();
  bool _saving = false;
  bool _busyLinks = false;

  bool _productsExclude = false;
  bool _categoriesExclude = false;
  bool _brandsExclude = false;

  List<GroceryStore> _stores = [];
  List<GroceryCategory> _categories = [];
  List<GroceryProduct> _products = [];
  List<Map<String, dynamic>> _zones = [];
  final List<int> _productIds = [];
  final List<int> _categoryIds = [];
  final List<String> _brands = [];
  final List<int> _zoneIds = [];
  final _brandCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _c = widget.coupon ?? const PromoCoupon(status: 'draft');
    _productIds
      ..clear()
      ..addAll(_c.products.map((e) => e.productId));
    _categoryIds
      ..clear()
      ..addAll(_c.categories.map((e) => e.categoryId));
    _brands
      ..clear()
      ..addAll(_c.brands.map((e) => e.brand));
    _zoneIds
      ..clear()
      ..addAll(_c.zones.map((e) => e.zoneId));
    _loadOptions();
  }

  @override
  void dispose() {
    _brandCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadOptions() async {
    setState(() => _busyLinks = true);
    try {
      final results = await Future.wait([
        GroceryService.fetchStores(),
        PromoService.fetchZones(),
      ]);
      if (!mounted) return;
      _stores = results[0] as List<GroceryStore>;
      _zones = results[1] as List<Map<String, dynamic>>;
      await _loadCatalogForStore();
    } catch (_) {
    } finally {
      if (mounted) setState(() => _busyLinks = false);
    }
  }

  Future<void> _loadCatalogForStore() async {
    final storeId = _c.storeId;
    if (storeId == null) {
      setState(() {
        _categories = [];
        _products = [];
      });
      return;
    }
    try {
      final results = await Future.wait([
        GroceryService.fetchCategories(storeId),
        GroceryService.fetchAllProductsAdmin(storeId),
      ]);
      if (!mounted) return;
      setState(() {
        _categories = results[0] as List<GroceryCategory>;
        _products = results[1] as List<GroceryProduct>;
      });
    } catch (_) {}
  }

  void _pickStore(int? id) {
    setState(() {
      _c = _c.copyWith(scope: id == null ? 'global' : 'store', storeId: id);
    });
    if (id != null) _loadCatalogForStore();
  }

  Future<void> _pickProducts() async {
    if (_c.storeId == null) {
      _toast('Select a scope store first, then pick products.');
      return;
    }
    if (_products.isEmpty) await _loadCatalogForStore();
    if (!mounted || _products.isEmpty) {
      _toast('No products in this store.');
      return;
    }
    final selected = await showDialog<Set<int>>(
      context: context,
      builder: (ctx) => _MultiSelectDialog(
        title: 'Products',
        options: _products
            .map((p) => _Option(
                id: p.id,
                label: p.name,
                sub: '₹${p.price.round()} · ${p.unit}'))
            .toList(),
        selected: _productIds.toSet(),
      ),
    );
    if (selected != null && mounted) {
      setState(() {
        _productIds
          ..clear()
          ..addAll(selected);
      });
    }
  }

  Future<void> _pickCategories() async {
    if (_c.storeId == null) {
      _toast('Select a scope store first, then pick categories.');
      return;
    }
    if (_categories.isEmpty) await _loadCatalogForStore();
    if (!mounted || _categories.isEmpty) {
      _toast('No categories in this store.');
      return;
    }
    final selected = await showDialog<Set<int>>(
      context: context,
      builder: (ctx) => _MultiSelectDialog(
        title: 'Categories',
        options:
            _categories.map((c) => _Option(id: c.id, label: c.name)).toList(),
        selected: _categoryIds.toSet(),
      ),
    );
    if (selected != null && mounted) {
      setState(() {
        _categoryIds
          ..clear()
          ..addAll(selected);
      });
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

  void _addBrand() {
    final v = _brandCtrl.text.trim();
    if (v.isEmpty) return;
    if (_brands.any((b) => b.toLowerCase() == v.toLowerCase())) {
      _brandCtrl.clear();
      return;
    }
    setState(() => _brands.add(v));
    _brandCtrl.clear();
  }

  void _removeBrand(String v) => setState(() => _brands.remove(v));

  // ------------------------------------------------------------------
  // SAVE
  // ------------------------------------------------------------------

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) {
      _toast('Please fix the highlighted fields.');
      return;
    }
    if (_c.couponType == 'bxgy_free' &&
        (_c.bxgyBuyQty == null || _c.bxgyGetQty == null)) {
      _toast('Buy/get quantities are required for BxGy.');
      return;
    }
    if (_c.couponType == 'tiered' && _c.tiers.isEmpty) {
      _toast('At least one tier is required for a tiered coupon.');
      return;
    }
    setState(() => _saving = true);
    try {
      final updated = _c.copyWith(
        products: [
          for (final id in _productIds)
            PromoCouponProductLink(
              productId: id,
              couponId: _c.id,
              mode: _productsExclude ? 'exclude' : 'include',
            ),
        ],
        categories: [
          for (final id in _categoryIds)
            PromoCouponCategoryLink(
              categoryId: id,
              couponId: _c.id,
              mode: _categoriesExclude ? 'exclude' : 'include',
            ),
        ],
        brands: [
          for (final b in _brands)
            PromoCouponBrandLink(
              brand: b,
              couponId: _c.id,
              mode: _brandsExclude ? 'exclude' : 'include',
            ),
        ],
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

  // ------------------------------------------------------------------
  // BUILD
  // ------------------------------------------------------------------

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
                  if (_c.couponType != 'product_percent' &&
                      _c.couponType != 'category_percent' &&
                      _c.couponType != 'brand_percent')
                    _num('Max discount (₹)', _c.maxDiscount,
                        (v) => _c = _c.copyWith(maxDiscount: v)),
                ]),
              if (_c.couponType == 'fixed' ||
                  _c.couponType == 'product_fixed' ||
                  _c.couponType == 'first_order')
                _num('Value (₹)', _c.value, (v) => _c = _c.copyWith(value: v)),
              if (_c.couponType == 'delivery_fixed')
                _num('Delivery discount (₹)', _c.value,
                    (v) => _c = _c.copyWith(value: v)),
              if (_c.couponType == 'delivery_percent')
                _num('Delivery discount (%)', _c.value,
                    (v) => _c = _c.copyWith(value: v)),
              if (_c.couponType == 'bxgy_free') ...[
                _int('Buy quantity', _c.bxgyBuyQty,
                    (v) => _c = _c.copyWith(bxgyBuyQty: v)),
                _int('Get free quantity', _c.bxgyGetQty,
                    (v) => _c = _c.copyWith(bxgyGetQty: v)),
              ],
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
              Row(children: [
                Expanded(
                  child: _txt('From time (HH:MM)',
                      initial: _c.validFromTime ?? '',
                      onChanged: (v) => _c = _c.copyWith(
                          validFromTime: v.isEmpty ? null : v)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _txt('To time (HH:MM)',
                      initial: _c.validToTime ?? '',
                      onChanged: (v) => _c = _c.copyWith(
                          validToTime: v.isEmpty ? null : v)),
                ),
              ]),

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
              _int('Daily redemptions cap', _c.dailyRedemptionLimit,
                  (v) => _c = _c.copyWith(dailyRedemptionLimit: v)),
              _int('Per-customer daily cap', _c.perCustomerDailyLimit,
                  (v) => _c = _c.copyWith(perCustomerDailyLimit: v)),

              _section('SCOPE & LINKS'),
              _storePicker(),
              const SizedBox(height: 4),
              _LinkGroupTile(
                icon: Icons.inventory_2_outlined,
                label: 'Products',
                summary: _productIds.isEmpty
                    ? 'None selected'
                    : '${_productIds.length} selected'
                        '${_productsExclude ? " (exclude)" : ""}',
                exclude: _productsExclude,
                busy: _busyLinks,
                onToggleExclude: (v) => setState(() => _productsExclude = v),
                onEdit: _pickProducts,
              ),
              _LinkGroupTile(
                icon: Icons.category_outlined,
                label: 'Categories',
                summary: _categoryIds.isEmpty
                    ? 'None selected'
                    : '${_categoryIds.length} selected'
                        '${_categoriesExclude ? " (exclude)" : ""}',
                exclude: _categoriesExclude,
                busy: _busyLinks,
                onToggleExclude: (v) => setState(() => _categoriesExclude = v),
                onEdit: _pickCategories,
              ),
              _brandEditor(),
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
      _c.couponType == 'percent' ||
      _c.couponType == 'flash' ||
      _c.couponType == 'product_percent' ||
      _c.couponType == 'category_percent' ||
      _c.couponType == 'brand_percent';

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

  Widget _storePicker() {
    return DropdownButtonFormField<int?>(
      initialValue: _c.storeId,
      decoration: InputDecoration(
        labelText: 'Scope',
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        isDense: true,
      ),
      items: [
        const DropdownMenuItem<int?>(
            value: null, child: Text('Global (all stores)')),
        for (final s in _stores)
          DropdownMenuItem<int?>(value: s.id, child: Text(s.name)),
      ],
      onChanged: (v) => _pickStore(v),
    );
  }

  Widget _brandEditor() {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.local_offer_outlined,
                    size: 18, color: Color(0xFF2563EB)),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text('Brands',
                      style: TextStyle(
                          fontSize: 14, fontWeight: FontWeight.bold)),
                ),
                if (_brands.isNotEmpty)
                  Text(
                    _brandsExclude ? '(exclude)' : '(include)',
                    style:
                        const TextStyle(fontSize: 11, color: Colors.grey),
                  ),
                const SizedBox(width: 6),
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(value: false, label: Text('In')),
                    ButtonSegment(value: true, label: Text('Ex')),
                  ],
                  selected: {_brandsExclude},
                  showSelectedIcon: false,
                  style: const ButtonStyle(
                    visualDensity: VisualDensity.compact,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onSelectionChanged: (s) =>
                      setState(() => _brandsExclude = s.first),
                ),
              ],
            ),
            if (_brands.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final b in _brands)
                    InputChip(
                      label: Text(b),
                      onDeleted: () => _removeBrand(b),
                    ),
                ],
              ),
            ],
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _brandCtrl,
                      decoration: InputDecoration(
                        hintText: 'Add a brand, e.g. Tata',
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                        isDense: true,
                      ),
                      onSubmitted: (_) => _addBrand(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    onPressed: _addBrand,
                    icon: const Icon(Icons.add_circle_outline,
                        color: Color(0xFF2563EB)),
                    tooltip: 'Add brand',
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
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
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('In')),
                ButtonSegment(value: true, label: Text('Ex')),
              ],
              selected: {exclude},
              showSelectedIcon: false,
              style: const ButtonStyle(
                visualDensity: VisualDensity.compact,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              onSelectionChanged: (s) => onToggleExclude(s.first),
            ),
            const SizedBox(width: 8),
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

/// Checkbox multi-select dialog returning the chosen ids as a [Set].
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