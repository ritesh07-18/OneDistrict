import 'package:flutter/material.dart';
import 'package:onedistrict/features/location/models/picked_location.dart';
import 'package:onedistrict/features/location/screens/location_picker_screen.dart';
import 'package:onedistrict/features/grocery/services/grocery_service.dart';
import 'package:onedistrict/core/widgets/one_district_shimmer_skeleton.dart';
import 'package:onedistrict/core/widgets/one_district_three_dot_loader.dart';

/// Owner/admin manager for a store's optional delivery zones.
///
/// A store with no zones still delivers within its own `service_radius_km`
/// (edited on the store form). A zone lets a store extend coverage or apply a
/// different delivery charge / minimum order to a specific area.
class GroceryDeliveryZonesScreen extends StatefulWidget {
  final int storeId;
  const GroceryDeliveryZonesScreen({super.key, required this.storeId});

  @override
  State<GroceryDeliveryZonesScreen> createState() =>
      _GroceryDeliveryZonesScreenState();
}

class _GroceryDeliveryZonesScreenState
    extends State<GroceryDeliveryZonesScreen> {
  List<Map<String, dynamic>> _zones = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final zones = await GroceryService.fetchDeliveryZones(widget.storeId);
      if (!mounted) return;
      setState(() {
        _zones = zones;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      _snack('Could not load zones: $e');
    }
  }

  Future<void> _edit({Map<String, dynamic>? zone}) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _ZoneEditor(storeId: widget.storeId, zone: zone),
    );
    if (saved == true) _load();
  }

  Future<void> _delete(Map<String, dynamic> zone) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete zone?'),
        content: Text('Remove "${zone['name']}"?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Delete')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await GroceryService.deleteDeliveryZone((zone['id'] as num).toInt());
      _load();
    } catch (e) {
      _snack('Delete failed: $e');
    }
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(duration: const Duration(seconds: 3), content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Delivery Zones'),
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(),
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_location_alt),
        label: const Text('Add zone'),
      ),
      body: _loading
          ? OneDistrictShimmerSkeleton.list()
          : _zones.isEmpty
              ? ListView(
                  children: const [
                    SizedBox(height: 120),
                    Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Text(
                          'No custom zones. The store delivers within its '
                          'service radius. Add a zone to extend coverage or '
                          'set a different charge.',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                  ],
                )
              : ListView.separated(
                  padding: const EdgeInsets.only(bottom: 88),
                  itemCount: _zones.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, i) {
                    final z = _zones[i];
                    final active = z['is_active'] != false;
                    return ListTile(
                      leading: Icon(
                        Icons.radar,
                        color: active
                            ? const Color(0xFF16A34A)
                            : Colors.grey,
                      ),
                      title: Text(z['name']?.toString() ?? 'Zone'),
                      subtitle: Text(_describe(z)),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.edit, size: 20),
                            onPressed: () => _edit(zone: z),
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete_outline,
                                size: 20, color: Colors.red),
                            onPressed: () => _delete(z),
                          ),
                        ],
                      ),
                    );
                  },
                ),
    );
  }

  String _describe(Map<String, dynamic> z) {
    final parts = <String>[];
    final radius = z['radius_km'];
    if (radius != null) parts.add('${_nt(radius)} km');
    if (z['delivery_charge'] != null) {
      parts.add('₹${_nt(z['delivery_charge'])} delivery');
    }
    if (z['min_order_value'] != null) {
      parts.add('min ₹${_nt(z['min_order_value'])}');
    }
    if (z['is_active'] == false) parts.add('hidden');
    return parts.isEmpty ? 'radius zone' : parts.join(' · ');
  }

  String _nt(dynamic v) {
    final d = (v as num?)?.toDouble() ?? 0;
    return d == d.roundToDouble() ? d.toInt().toString() : d.toString();
  }
}

class _ZoneEditor extends StatefulWidget {
  final int storeId;
  final Map<String, dynamic>? zone;
  const _ZoneEditor({required this.storeId, this.zone});

  @override
  State<_ZoneEditor> createState() => _ZoneEditorState();
}

class _ZoneEditorState extends State<_ZoneEditor> {
  late final TextEditingController _name;
  late final TextEditingController _radius;
  late final TextEditingController _charge;
  late final TextEditingController _freeThreshold;
  late final TextEditingController _minOrder;
  PickedLocation? _center;
  bool _active = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final z = widget.zone;
    _name = TextEditingController(text: z?['name']?.toString() ?? 'Delivery zone');
    _radius = TextEditingController(text: _nt(z?['radius_km']) ?? '5');
    _charge = TextEditingController(text: _nt(z?['delivery_charge']) ?? '');
    _freeThreshold =
        TextEditingController(text: _nt(z?['free_delivery_threshold']) ?? '');
    _minOrder = TextEditingController(text: _nt(z?['min_order_value']) ?? '');
    _active = z?['is_active'] != false;
    final lat = (z?['center_lat'] as num?)?.toDouble();
    final lng = (z?['center_lng'] as num?)?.toDouble();
    if (lat != null && lng != null) {
      _center = PickedLocation(latitude: lat, longitude: lng);
    }
  }

  String? _nt(dynamic v) {
    if (v == null) return null;
    final d = (v as num).toDouble();
    return d == d.roundToDouble() ? d.toInt().toString() : d.toString();
  }

  @override
  void dispose() {
    _name.dispose();
    _radius.dispose();
    _charge.dispose();
    _freeThreshold.dispose();
    _minOrder.dispose();
    super.dispose();
  }

  Future<void> _pickCenter() async {
    final result = await Navigator.push<PickedLocation>(
      context,
      MaterialPageRoute(
        builder: (_) => LocationPickerScreen(initialCenter: _center?.latLng),
      ),
    );
    if (result != null) setState(() => _center = result);
  }

  double? _num(TextEditingController c) {
    final t = c.text.trim();
    return t.isEmpty ? null : double.tryParse(t);
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) {
      _snack('Name is required');
      return;
    }
    final radius = _num(_radius);
    if (radius == null || radius <= 0 || _center == null) {
      _snack('Set a center and a radius greater than 0');
      return;
    }
    setState(() => _saving = true);
    try {
      await GroceryService.saveDeliveryZone(
        id: (widget.zone?['id'] as num?)?.toInt(),
        storeId: widget.storeId,
        name: _name.text.trim(),
        zoneType: 'radius',
        centerLat: _center!.latitude,
        centerLng: _center!.longitude,
        radiusKm: radius,
        deliveryCharge: _num(_charge),
        freeDeliveryThreshold: _num(_freeThreshold),
        minOrderValue: _num(_minOrder),
        isActive: _active,
      );
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      _snack('Save failed: $e');
    }
  }

  void _snack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(duration: const Duration(seconds: 3), content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final insets = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 8, 16, insets + 16),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.zone == null ? 'Add delivery zone' : 'Edit delivery zone',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _name,
              decoration: const InputDecoration(
                labelText: 'Zone name',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _radius,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Radius (km)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _pickCenter,
              icon: const Icon(Icons.map),
              label: Text(
                _center == null
                    ? 'Pick zone center on map'
                    : '${_center!.latitude.toStringAsFixed(4)}, '
                        '${_center!.longitude.toStringAsFixed(4)}',
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _charge,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Delivery charge',
                      prefixText: '₹ ',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _freeThreshold,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Free above',
                      prefixText: '₹ ',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _minOrder,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                labelText: 'Minimum order',
                prefixText: '₹ ',
                border: OutlineInputBorder(),
              ),
            ),
            SwitchListTile(
              value: _active,
              onChanged: (v) => setState(() => _active = v),
              title: const Text('Active'),
              contentPadding: EdgeInsets.zero,
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton(
                onPressed: _saving ? null : _save,
                style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF2563EB)),
                child: _saving
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: OneDistrictThreeDotLoader(color: Colors.white),
                      )
                    : const Text('Save zone'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
