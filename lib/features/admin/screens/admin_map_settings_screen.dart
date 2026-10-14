import 'package:flutter/material.dart';
import 'package:onedistrict/core/widgets/one_district_shimmer_skeleton.dart';
import 'package:onedistrict/core/widgets/one_district_three_dot_loader.dart';
import 'package:onedistrict/features/location/services/geo_query_service.dart';

/// Master-admin editor for the `geo_settings` table.
///
/// Two keys are managed here:
///   * `discovery`          -> { max_km, default_km, tiers_km: [..] }
///   * `category_defaults`  -> { Vehicle: 10, Grocery: 5, ... }
class AdminMapSettingsScreen extends StatefulWidget {
  const AdminMapSettingsScreen({super.key});

  @override
  State<AdminMapSettingsScreen> createState() => _AdminMapSettingsScreenState();
}

class _AdminMapSettingsScreenState extends State<AdminMapSettingsScreen> {
  final _maxKm = TextEditingController();
  final _defaultKm = TextEditingController();
  final _tiers = TextEditingController();
  final Map<String, TextEditingController> _categoryControllers = {};

  bool _loading = true;
  bool _saving = false;
  String? _error;

  static const _categories = [
    'Vehicle',
    'Property',
    'Service',
    'Business',
    'Grocery',
    'Event',
  ];

  @override
  void initState() {
    super.initState();
    for (final c in _categories) {
      _categoryControllers[c] = TextEditingController();
    }
    _load();
  }

  @override
  void dispose() {
    _maxKm.dispose();
    _defaultKm.dispose();
    _tiers.dispose();
    for (final c in _categoryControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final settings = await GeoQueryService.fetchSettings();
      final discovery = settings['discovery'];
      final categories = settings['category_defaults'];
      if (!mounted) return;
      if (discovery is Map) {
        _maxKm.text = _numText(discovery['max_km']);
        _defaultKm.text = _numText(discovery['default_km']);
        final tiers = discovery['tiers_km'];
        _tiers.text = tiers is List
            ? tiers.map((e) => _numText(e)).where((e) => e.isNotEmpty).join(', ')
            : '';
      }
      if (categories is Map) {
        for (final c in _categories) {
          _categoryControllers[c]!.text = _numText(categories[c]);
        }
      }
      setState(() => _loading = false);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  String _numText(dynamic value) {
    if (value == null) return '';
    if (value is num) {
      return value == value.roundToDouble()
          ? value.toInt().toString()
          : value.toString();
    }
    return value.toString();
  }

  double? _parse(String raw) {
    final cleaned = raw.trim();
    if (cleaned.isEmpty) return null;
    return double.tryParse(cleaned);
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final maxKm = _parse(_maxKm.text);
      final defaultKm = _parse(_defaultKm.text);
      final tiers = _tiers.text
          .split(',')
          .map(_parse)
          .whereType<double>()
          .toList();

      await GeoQueryService.saveSetting('discovery', {
        'max_km': maxKm ?? 10,
        'default_km': defaultKm ?? 10,
        'tiers_km': tiers.isEmpty ? [5, 10] : tiers,
      });

      final categories = <String, double>{};
      for (final c in _categories) {
        final v = _parse(_categoryControllers[c]!.text);
        if (v != null) categories[c] = v;
      }
      await GeoQueryService.saveSetting('category_defaults', categories);

      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(duration: Duration(seconds: 3), content: Text('Settings saved')),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(duration: const Duration(seconds: 3), content: Text('Save failed: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Discovery Radius'),
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
      ),
      body: _loading
          ? OneDistrictShimmerSkeleton.list()
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_error!, textAlign: TextAlign.center),
                        const SizedBox(height: 12),
                        FilledButton(
                            onPressed: _load, child: const Text('Retry')),
                      ],
                    ),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    const Text(
                      'A radius around a point is not a city boundary. These '
                      'values cap user-facing discovery; store delivery zones '
                      'are set per store and are not limited here.',
                      style: TextStyle(fontSize: 13, color: Colors.grey),
                    ),
                    const SizedBox(height: 16),
                    _field(_maxKm, 'Max radius (km)',
                        'Hard ceiling for user-facing discovery'),
                    const SizedBox(height: 12),
                    _field(_defaultKm, 'Default radius (km)',
                        'Used when a feature has no specific value'),
                    const SizedBox(height: 12),
                    _field(_tiers, 'Radius tiers (km)',
                        'Comma separated, e.g. 5, 10, 15'),
                    const SizedBox(height: 24),
                    const Text(
                      'Per-category defaults (km)',
                      style: TextStyle(
                          fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 12),
                    for (final c in _categories) ...[
                      _field(_categoryControllers[c]!, c, null),
                      const SizedBox(height: 12),
                    ],
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 50,
                      child: FilledButton.icon(
                        onPressed: _saving ? null : _save,
                        style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF2563EB)),
                        icon: _saving
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: OneDistrictThreeDotLoader(
                                    dotSize: 6, color: Colors.white),
                              )
                            : const Icon(Icons.save),
                        label: const Text('Save settings'),
                      ),
                    ),
                  ],
                ),
    );
  }

  Widget _field(TextEditingController controller, String label,
      String? helper) {
    return TextField(
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: InputDecoration(
        labelText: label,
        helperText: helper,
        border: const OutlineInputBorder(),
      ),
    );
  }
}
