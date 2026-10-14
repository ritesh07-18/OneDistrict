import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:onedistrict/l10n/language_provider.dart';
import 'package:onedistrict/core/utils/error_message.dart';
import 'package:onedistrict/core/widgets/one_district_shimmer_skeleton.dart';
import 'package:onedistrict/features/grocery/models/grocery_models.dart';
import 'package:onedistrict/features/grocery/services/grocery_service.dart';
import 'package:onedistrict/features/promotions/models/promo_models.dart';
import 'package:onedistrict/features/promotions/services/promo_service.dart';

/// Campaigns & Banners, Delivery Pricing rules and promo settings, all in one
/// tabbed section for the founder console.
class AdminPromotionsAddonsScreen extends StatefulWidget {
  const AdminPromotionsAddonsScreen({super.key});

  @override
  State<AdminPromotionsAddonsScreen> createState() =>
      _AdminPromotionsAddonsScreenState();
}

class _AdminPromotionsAddonsScreenState
    extends State<AdminPromotionsAddonsScreen> {
  @override
  Widget build(BuildContext context) {
    final tr = Provider.of<LanguageProvider>(context).tr;
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: Text(tr('promo_campaigns_delivery')),
          backgroundColor: const Color(0xFF2563EB),
          foregroundColor: Colors.white,
          bottom: const TabBar(
            tabs: [
              Tab(icon: Icon(Icons.campaign_outlined), text: 'Campaigns'),
              Tab(icon: Icon(Icons.local_shipping_outlined), text: 'Delivery'),
              Tab(icon: Icon(Icons.settings_outlined), text: 'Settings'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [
            _CampaignsPane(),
            _DeliveryRulesPane(),
            _SettingsPane(),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// CAMPAIGNS
// ---------------------------------------------------------------------------

class _CampaignsPane extends StatefulWidget {
  const _CampaignsPane();

  @override
  State<_CampaignsPane> createState() => _CampaignsPaneState();
}

class _CampaignsPaneState extends State<_CampaignsPane> {
  List<PromoCampaign> _items = [];
  List<PromoCoupon> _coupons = [];
  bool _loading = true;
  String _error = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = '';
    });
    try {
      final results = await Future.wait([
        PromoService.fetchCampaigns(),
        PromoService.fetchCoupons(),
      ]);
      if (!mounted) return;
      setState(() {
        _items = results[0] as List<PromoCampaign>;
        _coupons = results[1] as List<PromoCoupon>;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = userErrorMessage(e);
      });
    }
  }

  Future<void> _edit([PromoCampaign? c]) async {
    final result = await showDialog<_EditResult>(
      context: context,
      builder: (_) => _CampaignDialog(
        campaign: c,
        coupons: _coupons,
      ),
    );
    if (result == null || !mounted) return;
    setState(() => _loading = true);
    try {
      if (result.delete) {
        if (c != null) await PromoService.deleteCampaign(c.id);
      } else if (result.campaign != null) {
        await PromoService.saveCampaign(result.campaign!);
      }
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(duration: const Duration(seconds: 3), content: Text(userErrorMessage(e))));
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tr = Provider.of<LanguageProvider>(context).tr;
    return Stack(
      children: [
        _loading
            ? OneDistrictShimmerSkeleton.list()
            : _error.isNotEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(_error),
                        TextButton.icon(
                          onPressed: _load,
                          icon: const Icon(Icons.refresh),
                          label: Text(tr('retry')),
                        ),
                      ],
                    ),
                  )
                : _items.isEmpty
                    ? Center(
                        child: Text('No campaigns yet — add your first banner.',
                            style: TextStyle(color: Colors.grey.shade600)),
                      )
                    : RefreshIndicator(
                        onRefresh: _load,
                        child: ListView.separated(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.all(16),
                          itemCount: _items.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 10),
                          itemBuilder: (context, i) {
                            final c = _items[i];
                            PromoCoupon? coupon;
                            for (final x in _coupons) {
                              if (x.id == c.couponId) {
                                coupon = x;
                                break;
                              }
                            }
                            return Card(
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14)),
                              color: Theme.of(context).colorScheme.surface,
                              child: ListTile(
                                onTap: () => _edit(c),
                                leading: CircleAvatar(
                                  radius: 22,
                                  backgroundColor: const Color(0xFF2563EB)
                                      .withValues(alpha: 0.10),
                                  child: const Icon(Icons.campaign_outlined,
                                      color: Color(0xFF2563EB)),
                                ),
                                title: Text(c.name,
                                    style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.bold)),
                                subtitle: Text(
                                  '${c.headline.isEmpty ? c.description : c.headline}\n'
                                  '${coupon?.code ?? "No coupon"}  ·  ${c.status}',
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 12),
                                ),
                                trailing: PopupMenuButton<String>(
                                  onSelected: (v) {
                                    if (v == 'delete') _edit(c);
                                  },
                                  itemBuilder: (_) => const [
                                    PopupMenuItem(
                                      value: 'delete',
                                      child: Text('Delete',
                                          style: TextStyle(color: Colors.red)),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
        Positioned(
          right: 0,
          bottom: 0,
          child: FloatingActionButton.extended(
            onPressed: () => _edit(),
            backgroundColor: const Color(0xFF2563EB),
            foregroundColor: Colors.white,
            icon: const Icon(Icons.add),
            label: const Text('New Campaign'),
          ),
        ),
      ],
    );
  }
}

class _CampaignDialog extends StatefulWidget {
  final PromoCampaign? campaign;
  final List<PromoCoupon> coupons;
  const _CampaignDialog({this.campaign, required this.coupons});

  @override
  State<_CampaignDialog> createState() => _CampaignDialogState();
}

class _CampaignDialogState extends State<_CampaignDialog> {
  late PromoCampaign _c;
  late final _name = TextEditingController(text: _c.name);
  late final _headline = TextEditingController(text: _c.headline);
  late final _desc = TextEditingController(text: _c.description);
  late final _image = TextEditingController(text: _c.imageUrl);
  late final _imageMobile = TextEditingController(text: _c.imageUrlMobile);
  late final _deepLink = TextEditingController(text: _c.deepLink);
  late final _order = TextEditingController(text: '${_c.displayOrder}');

  @override
  void initState() {
    super.initState();
    _c = widget.campaign ?? const PromoCampaign(status: 'draft');
  }

  @override
  void dispose() {
    _name.dispose();
    _headline.dispose();
    _desc.dispose();
    _image.dispose();
    _imageMobile.dispose();
    _deepLink.dispose();
    _order.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final couponOptions = [
      const DropdownMenuItem<int?>(value: null, child: Text('— None —')),
      for (final c in widget.coupons)
        DropdownMenuItem<int?>(value: c.id, child: Text(c.code)),
    ];
    return AlertDialog(
      title: Text(_c.isNew ? 'New Campaign' : 'Edit Campaign'),
      content: SingleChildScrollView(
        child: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _field(_name, 'Name'),
              _field(_headline, 'Headline'),
              _field(_desc, 'Description', maxLines: 2),
              _field(_image, 'Image URL'),
              _field(_imageMobile, 'Image URL (mobile)'),
              DropdownButtonFormField<int?>(
                initialValue: _c.couponId,
                decoration: const InputDecoration(
                    labelText: 'Linked coupon', isDense: true),
                items: couponOptions,
                onChanged: (v) => setState(() => _c = _c.copyWith(couponId: v)),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _c.status,
                decoration: const InputDecoration(
                    labelText: 'Status', isDense: true),
                items: const [
                  DropdownMenuItem(value: 'draft', child: Text('draft')),
                  DropdownMenuItem(value: 'active', child: Text('active')),
                  DropdownMenuItem(value: 'paused', child: Text('paused')),
                  DropdownMenuItem(value: 'archived', child: Text('archived')),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _c = _c.copyWith(status: v));
                },
              ),
              const SizedBox(height: 12),
              _field(_order, 'Display order', digits: true),
              _field(_deepLink, 'Deep link (optional)'),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, null),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () {
            final updated = _c.copyWith(
              name: _name.text.trim(),
              headline: _headline.text.trim(),
              description: _desc.text.trim(),
              imageUrl: _image.text.trim(),
              imageUrlMobile: _imageMobile.text.trim(),
              deepLink: _deepLink.text.trim(),
              displayOrder: int.tryParse(_order.text) ?? _c.displayOrder,
            );
            Navigator.pop(
                context,
                _EditResult(
                  campaign: updated,
                  delete: false,
                ));
          },
          child: const Text('Save', style: TextStyle(fontWeight: FontWeight.bold)),
        ),
        if (!_c.isNew)
          TextButton(
            onPressed: () {
              Navigator.pop(
                  context,
                  _EditResult(campaign: _c, delete: true));
            },
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
      ],
    );
  }

  Widget _field(TextEditingController c, String label,
      {int maxLines = 1, bool digits = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: c,
        maxLines: maxLines,
        inputFormatters: digits
            ? [FilteringTextInputFormatter.digitsOnly]
            : null,
        decoration: InputDecoration(
          labelText: label,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
          isDense: true,
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// DELIVERY RULES
// ---------------------------------------------------------------------------

class _DeliveryRulesPane extends StatefulWidget {
  const _DeliveryRulesPane();

  @override
  State<_DeliveryRulesPane> createState() => _DeliveryRulesPaneState();
}

class _DeliveryRulesPaneState extends State<_DeliveryRulesPane> {
  List<PromoDeliveryRule> _items = [];
  List<GroceryStore> _stores = [];
  List<Map<String, dynamic>> _zones = [];
  bool _loading = true;
  String _error = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = '';
    });
    try {
      final results = await Future.wait([
        PromoService.fetchDeliveryRules(),
        GroceryService.fetchStores(),
        PromoService.fetchZones(),
      ]);
      if (!mounted) return;
      setState(() {
        _items = results[0] as List<PromoDeliveryRule>;
        _stores = results[1] as List<GroceryStore>;
        _zones = results[2] as List<Map<String, dynamic>>;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = userErrorMessage(e);
      });
    }
  }

  Future<void> _edit([PromoDeliveryRule? rule]) async {
    final result = await showDialog<_EditResult>(
      context: context,
      builder: (_) => _DeliveryRuleDialog(
        rule: rule,
        stores: _stores,
        zones: _zones,
      ),
    );
    if (result == null || !mounted) return;
    setState(() => _loading = true);
    try {
      if (result.delete) {
        if (rule != null) await PromoService.deleteDeliveryRule(rule.id);
      } else if (result.rule != null) {
        await PromoService.saveDeliveryRule(result.rule!);
      }
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(duration: const Duration(seconds: 3), content: Text(userErrorMessage(e))));
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tr = Provider.of<LanguageProvider>(context).tr;
    return Stack(
      children: [
        _loading
            ? OneDistrictShimmerSkeleton.list()
            : _error.isNotEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(_error),
                        TextButton.icon(
                          onPressed: _load,
                          icon: const Icon(Icons.refresh),
                          label: Text(tr('retry')),
                        ),
                      ],
                    ),
                  )
                : _items.isEmpty
                    ? Center(
                        child: Text('No delivery rules yet.',
                            style: TextStyle(color: Colors.grey.shade600)),
                      )
                    : RefreshIndicator(
                        onRefresh: _load,
                        child: ListView.separated(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.all(16),
                          itemCount: _items.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 10),
                          itemBuilder: (context, i) {
                            final r = _items[i];
                            return Card(
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14)),
                              color: Theme.of(context).colorScheme.surface,
                              child: ListTile(
                                onTap: () => _edit(r),
                                leading: Icon(
                                  r.isActive
                                      ? Icons.check_circle
                                      : Icons.pause_circle_outline,
                                  color: r.isActive
                                      ? const Color(0xFF16A34A)
                                      : const Color(0xFF64748B),
                                ),
                                title: Text(r.name,
                                    style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.bold)),
                                subtitle: Text(
                                  '${r.ruleScope} · ${r.ruleType} · '
                                  'base ₹${r.baseFee.toStringAsFixed(0)}'
                                  '${r.freeAbove > 0 ? " · free ≥ ₹${r.freeAbove.toStringAsFixed(0)}" : ""}',
                                  style: const TextStyle(fontSize: 12),
                                ),
                                trailing: PopupMenuButton<String>(
                                  onSelected: (v) {
                                    if (v == 'delete') _edit(r);
                                  },
                                  itemBuilder: (_) => const [
                                    PopupMenuItem(
                                      value: 'delete',
                                      child: Text('Delete',
                                          style: TextStyle(color: Colors.red)),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
        Positioned(
          right: 0,
          bottom: 0,
          child: FloatingActionButton.extended(
            onPressed: () => _edit(),
            backgroundColor: const Color(0xFF2563EB),
            foregroundColor: Colors.white,
            icon: const Icon(Icons.add),
            label: const Text('New Rule'),
          ),
        ),
      ],
    );
  }
}

class _DeliveryRuleDialog extends StatefulWidget {
  final PromoDeliveryRule? rule;
  final List<GroceryStore> stores;
  final List<Map<String, dynamic>> zones;
  const _DeliveryRuleDialog({
    this.rule,
    required this.stores,
    required this.zones,
  });

  @override
  State<_DeliveryRuleDialog> createState() => _DeliveryRuleDialogState();
}

class _DeliveryRuleDialogState extends State<_DeliveryRuleDialog> {
  late PromoDeliveryRule _r;
  late final _name = TextEditingController(text: _r.name);
  late final _base = TextEditingController(
      text: _r.baseFee == 0 ? '' : _r.baseFee.toStringAsFixed(0));
  late final _freeAbove = TextEditingController(
      text: _r.freeAbove == 0 ? '' : _r.freeAbove.toStringAsFixed(0));
  late final _perKm = TextEditingController(
      text: _r.perKm == 0 ? '' : _r.perKm.toStringAsFixed(1));
  late final _min =
      TextEditingController(text: _r.minFee == 0 ? '' : _r.minFee.toStringAsFixed(0));
  late final _max =
      TextEditingController(text: _r.maxFee == 0 ? '' : _r.maxFee.toStringAsFixed(0));
  late final _priority = TextEditingController(text: '${_r.priority}');

  @override
  void initState() {
    super.initState();
    _r = widget.rule ??
        const PromoDeliveryRule(ruleScope: 'global', ruleType: 'flat');
  }

  @override
  void dispose() {
    _name.dispose();
    _base.dispose();
    _freeAbove.dispose();
    _perKm.dispose();
    _min.dispose();
    _max.dispose();
    _priority.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(_r.isNew ? 'New Delivery Rule' : 'Edit Delivery Rule'),
      content: SingleChildScrollView(
        child: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _field(_name, 'Name'),
              DropdownButtonFormField<String>(
                initialValue: _r.ruleScope,
                decoration: const InputDecoration(
                    labelText: 'Scope', isDense: true),
                items: const [
                  DropdownMenuItem(value: 'global', child: Text('Global')),
                  DropdownMenuItem(value: 'store', child: Text('Store')),
                  DropdownMenuItem(value: 'zone', child: Text('Zone')),
                ],
                onChanged: (v) {
                  if (v != null) {
                    setState(() => _r = _r.copyWith(
                        ruleScope: v,
                        storeId: v == 'store' ? _r.storeId : null,
                        zoneId: v == 'zone' ? _r.zoneId : null));
                  }
                },
              ),
              if (_r.ruleScope == 'store') ...[
                const SizedBox(height: 12),
                DropdownButtonFormField<int?>(
                  initialValue: _r.storeId,
                  decoration:
                      const InputDecoration(labelText: 'Store', isDense: true),
                  items: [
                    for (final s in widget.stores)
                      DropdownMenuItem<int?>(
                          value: s.id, child: Text(s.name)),
                  ],
                  onChanged: (v) => setState(() => _r = _r.copyWith(storeId: v)),
                ),
              ],
              if (_r.ruleScope == 'zone') ...[
                const SizedBox(height: 12),
                DropdownButtonFormField<int?>(
                  initialValue: _r.zoneId,
                  decoration:
                      const InputDecoration(labelText: 'Zone', isDense: true),
                  items: [
                    for (final z in widget.zones)
                      DropdownMenuItem<int?>(
                          value: (z['id'] as num).toInt(),
                          child: Text(z['name']?.toString() ?? 'Zone')),
                  ],
                  onChanged: (v) => setState(() => _r = _r.copyWith(zoneId: v)),
                ),
              ],
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _r.ruleType,
                decoration: const InputDecoration(
                    labelText: 'Rule type', isDense: true),
                items: const [
                  DropdownMenuItem(value: 'flat', child: Text('Flat fee')),
                  DropdownMenuItem(
                      value: 'free_above',
                      child: Text('Free above subtotal')),
                  DropdownMenuItem(
                      value: 'base_plus_distance',
                      child: Text('Base + per km')),
                  DropdownMenuItem(value: 'surcharge', child: Text('Surcharge')),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _r = _r.copyWith(ruleType: v));
                },
              ),
              const SizedBox(height: 12),
              _field(_base, 'Base fee (₹)'),
              if (_r.ruleType == 'free_above')
                _field(_freeAbove, 'Free delivery above (₹)'),
              if (_r.ruleType == 'base_plus_distance') _field(_perKm, 'Per km (₹)'),
              _field(_min, 'Minimum fee (₹)'),
              _field(_max, 'Maximum fee (₹)'),
              _field(_priority, 'Priority (lower wins)'),
              SwitchListTile(
                title: const Text('Active'),
                dense: true,
                contentPadding: EdgeInsets.zero,
                value: _r.isActive,
                onChanged: (v) => setState(() => _r = _r.copyWith(isActive: v)),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, null),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () {
            final updated = _r.copyWith(
              name: _name.text.trim(),
              baseFee: double.tryParse(_base.text) ?? 0,
              freeAbove: double.tryParse(_freeAbove.text) ?? 0,
              perKm: double.tryParse(_perKm.text) ?? 0,
              minFee: double.tryParse(_min.text) ?? 0,
              maxFee: double.tryParse(_max.text) ?? 0,
              priority: int.tryParse(_priority.text) ?? 100,
            );
            Navigator.pop(
                context,
                _EditResult(rule: updated, delete: false));
          },
          child:
              const Text('Save', style: TextStyle(fontWeight: FontWeight.bold)),
        ),
        if (!_r.isNew)
          TextButton(
            onPressed: () =>
                Navigator.pop(context, _EditResult(rule: _r, delete: true)),
            child:
                const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
      ],
    );
  }

  Widget _field(TextEditingController c, String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: c,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(
          labelText: label,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
          isDense: true,
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// SETTINGS
// ---------------------------------------------------------------------------

class _SettingsPane extends StatefulWidget {
  const _SettingsPane();

  @override
  State<_SettingsPane> createState() => _SettingsPaneState();
}

class _SettingsPaneState extends State<_SettingsPane> {
  static const List<String> _editableKeys = [
    'default_stacking_policy',
    'max_discount_percent',
    'allow_single_coupon_per_order',
    'auto_promotions_enabled',
    'campaigns_visible',
    'default_coupon_validity_days',
  ];

  final Map<String, TextEditingController> _controllers = {};
  bool _loading = true;
  bool _saving = false;
  String _error = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = '';
    });
    try {
      final s = await PromoService.fetchSettings();
      if (!mounted) return;
      setState(() {
        for (final k in _editableKeys) {
          _controllers.putIfAbsent(k, () => TextEditingController());
          _controllers[k]!.text = s[k] ?? '';
        }
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = userErrorMessage(e);
      });
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final updates = <String, String>{
        for (final k in _editableKeys)
          k: _controllers[k]!.text.trim(),
      };
      await PromoService.saveSettings(updates);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(duration: Duration(seconds: 3), content: Text('Settings saved')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(duration: const Duration(seconds: 3), content: Text(userErrorMessage(e))));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return _loading
        ? OneDistrictShimmerSkeleton.list()
        : _error.isNotEmpty
            ? Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(_error),
                    TextButton.icon(
                      onPressed: _load,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Retry'),
                    ),
                  ],
                ),
              )
            : ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  for (final k in _editableKeys)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: TextField(
                        controller: _controllers[k],
                        decoration: InputDecoration(
                          labelText: k,
                          helperText: _descriptions[k] ?? '',
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10)),
                          isDense: true,
                        ),
                      ),
                    ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 48,
                    child: ElevatedButton.icon(
                      onPressed: _saving ? null : _save,
                      icon: _saving
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Colors.white))
                          : const Icon(Icons.save_outlined),
                      label: const Text('Save Settings'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF2563EB),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                  ),
                ],
              );
  }

  static const Map<String, String> _descriptions = {
    'default_stacking_policy':
        'exclusive | product_then_coupon | coupon_then_product',
    'max_discount_percent': 'Hard ceiling on any single discount line (%)',
    'allow_single_coupon_per_order': 'true / false',
    'auto_promotions_enabled': 'Automatic product/category promotions',
    'campaigns_visible': 'Show campaigns on the customer grocery screen',
    'default_coupon_validity_days': 'Default validity window for new coupons',
  };
}

// ---------------------------------------------------------------------------
// SHARED
// ---------------------------------------------------------------------------

class _EditResult {
  final PromoCampaign? campaign;
  final PromoDeliveryRule? rule;
  final bool delete;
  const _EditResult({this.campaign, this.rule, required this.delete});
}