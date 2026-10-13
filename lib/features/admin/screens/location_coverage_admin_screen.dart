import 'package:flutter/material.dart';
import 'package:onedistrict/core/widgets/one_district_shimmer_skeleton.dart';
import 'package:onedistrict/features/location/services/geo_query_service.dart';
import 'package:onedistrict/features/admin/screens/admin_places_screen.dart';
import 'package:onedistrict/features/admin/screens/admin_map_settings_screen.dart';
import 'package:onedistrict/features/admin/screens/admin_listing_locations_screen.dart';

/// Master-admin "Location & Coverage" hub.
///
/// Pulls the coverage counters from `admin_geo_overview()` and routes to the
/// place list, the discovery-radius settings and the listing pin editor.
class LocationCoverageAdminScreen extends StatefulWidget {
  const LocationCoverageAdminScreen({super.key});

  @override
  State<LocationCoverageAdminScreen> createState() =>
      _LocationCoverageAdminScreenState();
}

class _LocationCoverageAdminScreenState
    extends State<LocationCoverageAdminScreen> {
  Map<String, dynamic> _overview = {};
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await GeoQueryService.overview();
      if (!mounted) return;
      setState(() {
        _overview = data;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  int _int(String key) => (_overview[key] as num?)?.toInt() ?? 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Location & Coverage'),
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (_loading)
              OneDistrictShimmerSkeleton.list(count: 4)
            else if (_error != null)
              _ErrorCard(message: _error!, onRetry: _load)
            else ...[
              Row(
                children: [
                  Expanded(
                    child: _stat('Listings', _int('listings_total'),
                        Icons.list_alt, const Color(0xFF2563EB)),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _stat('Pinned', _int('listings_with_coords'),
                        Icons.location_on, const Color(0xFF16A34A)),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _stat('Missing', _int('listings_without_coords'),
                        Icons.location_off, Colors.red),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _stat('Stores', _int('stores_total'),
                        Icons.storefront, Colors.orange),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _stat('Stores pinned', _int('stores_with_coords'),
                        Icons.place, const Color(0xFF16A34A)),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _stat('Places', _int('places_count'),
                        Icons.map, Colors.purple),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              _nav(
                'Cities & Places',
                'Add or edit the towns used for search and map centring',
                Icons.location_city,
                Colors.blue,
                () async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => const AdminPlacesScreen()),
                  );
                  _load();
                },
              ),
              const SizedBox(height: 12),
              _nav(
                'Discovery Radius',
                'Tune the nearby radius and per-category defaults',
                Icons.radar,
                Colors.teal,
                () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => const AdminMapSettingsScreen()),
                ),
              ),
              const SizedBox(height: 12),
              _nav(
                'Listing Pins',
                'Pin approved listings that are still missing coordinates',
                Icons.edit_location_alt,
                Colors.deepOrange,
                () async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => const AdminListingLocationsScreen()),
                  );
                  _load();
                },
              ),
              const SizedBox(height: 20),
              _DistrictBreakdown(
                data: _overview['listings_by_district'],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _stat(String label, int value, IconData icon, Color color) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Column(
          children: [
            Icon(icon, color: color, size: 26),
            const SizedBox(height: 4),
            Text(
              '$value',
              style: TextStyle(
                  fontSize: 20, fontWeight: FontWeight.bold, color: color),
            ),
            Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }

  Widget _nav(String title, String subtitle, IconData icon, Color color,
      VoidCallback onTap) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: color.withValues(alpha: 0.12),
          child: Icon(icon, color: color),
        ),
        title: Text(title,
            style: TextStyle(
                fontWeight: FontWeight.bold, color: scheme.onSurface)),
        subtitle: Text(subtitle,
            style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
        trailing: Icon(Icons.arrow_forward_ios,
            size: 16, color: scheme.onSurfaceVariant),
        onTap: onTap,
      ),
    );
  }
}

class _DistrictBreakdown extends StatelessWidget {
  final dynamic data;
  const _DistrictBreakdown({required this.data});

  @override
  Widget build(BuildContext context) {
    if (data is! Map || (data as Map).isEmpty) {
      return const SizedBox.shrink();
    }
    final entries = (data as Map).entries.toList()
      ..sort((a, b) =>
          ((b.value as num?) ?? 0).compareTo((a.value as num?) ?? 0));
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Approved listings by district',
                style: TextStyle(
                    fontWeight: FontWeight.bold, color: scheme.onSurface)),
            const SizedBox(height: 10),
            for (final e in entries)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  children: [
                    Expanded(
                      child: Text('${e.key}',
                          style: const TextStyle(fontSize: 13)),
                    ),
                    Text('${e.value}',
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ErrorCard extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const _ErrorCard({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            const Icon(Icons.error_outline, color: Colors.red, size: 40),
            const SizedBox(height: 10),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton(onPressed: onRetry, child: const Text('Retry')),
          ],
        ),
      ),
    );
  }
}
