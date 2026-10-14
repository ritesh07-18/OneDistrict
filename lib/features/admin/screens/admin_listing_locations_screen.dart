import 'package:flutter/material.dart';
import 'package:onedistrict/core/widgets/one_district_shimmer_skeleton.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:onedistrict/features/location/models/picked_location.dart';
import 'package:onedistrict/features/location/screens/location_picker_screen.dart';
import 'package:onedistrict/features/location/services/geo_query_service.dart';

/// Master-admin tool to pin approved listings that have no coordinates yet.
///
/// Unpinned listings still appear in "nearby" results via their town centre,
/// but a real pin makes the map and distances accurate.
class AdminListingLocationsScreen extends StatefulWidget {
  const AdminListingLocationsScreen({super.key});

  @override
  State<AdminListingLocationsScreen> createState() =>
      _AdminListingLocationsScreenState();
}

class _AdminListingLocationsScreenState
    extends State<AdminListingLocationsScreen> {
  final TextEditingController _search = TextEditingController();
  List<Map<String, dynamic>> _listings = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      var query = Supabase.instance.client
          .from('listings')
          .select('id, title, district, location, address, latitude, longitude')
          .eq('status', 'approved')
          .isFilter('latitude', null);
      final text = _search.text.trim();
      if (text.isNotEmpty) {
        query = query.ilike('title', '%$text%');
      }
      final data =
          await query.order('created_at', ascending: false).limit(300);
      if (!mounted) return;
      setState(() {
        _listings =
            data.map((e) => Map<String, dynamic>.from(e)).toList();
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

  Future<void> _pin(Map<String, dynamic> listing) async {
    final id = (listing['id'] as num?)?.toInt();
    if (id == null) return;
    final picked = await Navigator.push<PickedLocation>(
      context,
      MaterialPageRoute(
        builder: (_) => const LocationPickerScreen(),
      ),
    );
    if (picked == null) return;
    try {
      await GeoQueryService.setListingLocation(
        id,
        latitude: picked.latitude,
        longitude: picked.longitude,
        address: picked.address.isEmpty ? null : picked.address,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(duration: Duration(seconds: 3), content: Text('Listing pinned')),
      );
      _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(duration: const Duration(seconds: 3), content: Text('Failed: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Listing Pins'),
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              controller: _search,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _load(),
              decoration: InputDecoration(
                hintText: 'Search listings missing a pin…',
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
          Expanded(
            child: _loading
                ? OneDistrictShimmerSkeleton.list()
                : _error != null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(_error!, textAlign: TextAlign.center),
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: _load,
                        child: _listings.isEmpty
                            ? ListView(
                                children: const [
                                  SizedBox(height: 120),
                                  Center(
                                    child: Text(
                                        'Every approved listing has a pin'),
                                  ),
                                ],
                              )
                            : ListView.separated(
                                itemCount: _listings.length,
                                separatorBuilder: (_, _) =>
                                    const Divider(height: 1),
                                itemBuilder: (context, i) {
                                  final l = _listings[i];
                                  return ListTile(
                                    title: Text(
                                      l['title']?.toString() ?? '(untitled)',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    subtitle: Text(
                                      l['district']?.toString() ??
                                          l['location']?.toString() ??
                                          '',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    trailing: FilledButton.tonalIcon(
                                      onPressed: () => _pin(l),
                                      icon: const Icon(
                                          Icons.add_location_alt, size: 18),
                                      label: const Text('Pin'),
                                    ),
                                  );
                                },
                              ),
                      ),
          ),
        ],
      ),
    );
  }
}
