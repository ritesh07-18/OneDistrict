import 'package:flutter/material.dart';
import 'package:onedistrict/core/widgets/one_district_shimmer_skeleton.dart';
import 'package:onedistrict/core/widgets/one_district_three_dot_loader.dart';
import 'package:onedistrict/features/location/models/picked_location.dart';
import 'package:onedistrict/features/location/screens/location_picker_screen.dart';
import 'package:onedistrict/features/location/services/geo_query_service.dart';

/// Master-admin manager for the `places` table (supported cities / localities).
class AdminPlacesScreen extends StatefulWidget {
  const AdminPlacesScreen({super.key});

  @override
  State<AdminPlacesScreen> createState() => _AdminPlacesScreenState();
}

class _AdminPlacesScreenState extends State<AdminPlacesScreen> {
  List<GeoPlace> _places = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
    });
    try {
      final data = await GeoQueryService.fetchPlaces(activeOnly: false);
      if (!mounted) return;
      setState(() {
        _places = data;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(duration: const Duration(seconds: 3), content: Text('Load failed: $e')));
    }
  }

  Future<void> _delete(GeoPlace place) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete place?'),
        content: Text('Remove "${place.name}" from supported locations?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await GeoQueryService.deletePlace(place.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(duration: Duration(seconds: 3), content: Text('Place deleted')));
      _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(duration: const Duration(seconds: 3), content: Text('Delete failed: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Cities & Places'),
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openEditOrAdd(null),
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_location_alt),
        label: const Text('Add place'),
      ),
      body: _loading
          ? OneDistrictShimmerSkeleton.list()
          : RefreshIndicator(
              onRefresh: _load,
              child: _places.isEmpty
                  ? ListView(
                      children: const [
                        SizedBox(height: 120),
                        Center(child: Text('No places yet')),
                      ],
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.only(bottom: 88),
                      itemCount: _places.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (context, i) {
                        final p = _places[i];
                        return ListTile(
                          leading: Icon(
                            p.kind == 'city'
                                ? Icons.location_city
                                : Icons.place_outlined,
                            color: const Color(0xFF2563EB),
                          ),
                          title: Text(p.name),
                          subtitle: Text(
                            '${p.kind}  •  ${p.latitude.toStringAsFixed(4)}, '
                            '${p.longitude.toStringAsFixed(4)}'
                            '${p.isActive ? '' : '  •  hidden'}',
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.edit, size: 20),
                                onPressed: () => _openEditOrAdd(p),
                              ),
                              IconButton(
                                icon: const Icon(Icons.delete_outline,
                                    size: 20, color: Colors.red),
                                onPressed: () => _delete(p),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
    );
  }

  void _openEditOrAdd(GeoPlace? place) {
    showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _PlaceEditor(place: place),
    ).then((result) {
      if (result == true) _load();
    });
  }
}

class _PlaceEditor extends StatefulWidget {
  final GeoPlace? place;
  const _PlaceEditor({this.place});

  @override
  State<_PlaceEditor> createState() => _PlaceEditorState();
}

class _PlaceEditorState extends State<_PlaceEditor> {
  late final TextEditingController _name;
  late final TextEditingController _district;
  late String _kind;
  PickedLocation? _picked;
  bool _active = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final p = widget.place;
    _name = TextEditingController(text: p?.name ?? '');
    _district = TextEditingController(text: p?.district ?? '');
    _kind = p?.kind ?? 'city';
    _active = p?.isActive ?? true;
    if (p != null) {
      _picked = PickedLocation(
        latitude: p.latitude,
        longitude: p.longitude,
      );
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _district.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final result = await Navigator.push<PickedLocation>(
      context,
      MaterialPageRoute(
        builder: (_) => LocationPickerScreen(
          initialCenter: _picked?.latLng,
          initialAddress: null,
        ),
      ),
    );
    if (result != null) setState(() => _picked = result);
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) {
      _snack('Name is required');
      return;
    }
    if (_picked == null) {
      _snack('Pick the location on the map');
      return;
    }
    setState(() => _saving = true);
    try {
      await GeoQueryService.upsertPlace(
        id: widget.place?.id,
        name: _name.text.trim(),
        kind: _kind,
        district: _district.text.trim(),
        latitude: _picked!.latitude,
        longitude: _picked!.longitude,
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
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(duration: const Duration(seconds: 3), content: Text(msg)));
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
              widget.place == null ? 'Add place' : 'Edit place',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Name',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _kind,
              decoration: const InputDecoration(
                labelText: 'Kind',
                border: OutlineInputBorder(),
              ),
              items: const [
                DropdownMenuItem(value: 'city', child: Text('City')),
                DropdownMenuItem(value: 'area', child: Text('Area')),
                DropdownMenuItem(value: 'town', child: Text('Town')),
              ],
              onChanged: (v) => setState(() => _kind = v ?? 'city'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _district,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'District',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            SwitchListTile(
              value: _active,
              onChanged: (v) => setState(() => _active = v),
              title: const Text('Visible to users'),
              contentPadding: EdgeInsets.zero,
            ),
            const SizedBox(height: 4),
            OutlinedButton.icon(
              onPressed: _pick,
              icon: const Icon(Icons.map),
              label: Text(
                _picked == null
                    ? 'Pick location on map'
                    : '${_picked!.latitude.toStringAsFixed(4)}, '
                        '${_picked!.longitude.toStringAsFixed(4)}',
              ),
            ),
            const SizedBox(height: 16),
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
                        child: OneDistrictThreeDotLoader(
                            dotSize: 6, color: Colors.white),
                      )
                    : const Text('Save'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
