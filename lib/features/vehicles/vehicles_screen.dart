import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../listings/listing_details_screen.dart';
import 'package:provider/provider.dart';
import '../../language_provider.dart';
import '../../core/cache/cache_service.dart';
import '../../core/utils/image_utils.dart';
import '../../core/widgets/featured_widgets.dart';
import '../../core/widgets/rating_badge.dart';
import '../../core/widgets/image_placeholder.dart';
import 'package:cached_network_image/cached_network_image.dart';

class VehiclesScreen extends StatefulWidget {
  const VehiclesScreen({super.key});

  @override
  State<VehiclesScreen> createState() => _VehiclesScreenState();
}

class _VehiclesScreenState extends State<VehiclesScreen> {
  List<dynamic> vehicles = [];
  List<dynamic> featured = [];
  bool loading = true;
  bool error = false;
  String selectedCity = 'All Cities';
  int _page = 0;
  bool _loadingMore = false;
  bool _hasMore = true;
  static const int _pageSize = 20;

  @override
  void initState() {
    super.initState();
    loadVehicles();
    loadFeatured();
  }

  Future<void> loadFeatured() async {
    try {
      final data = await Supabase.instance.client
          .from('listings')
          .select()
          .eq('status', 'approved')
          .gt('expires_at', DateTime.now().toUtc())
          .eq('type', 'Vehicle')
          .eq('featured', true)
          .order('created_at', ascending: false)
          .limit(10);
      if (mounted) setState(() { featured = data; });
    } catch (_) {}
  }

  Future<void> loadVehicles() async {
    setState(() { loading = true; error = false; _page = 0; _hasMore = true; });
    try {
      final cacheKey = 'vehicles_all';
      final cached = CacheService.get(cacheKey);
      if (cached != null) {
        setState(() { vehicles = cached; loading = false; });
        return;
      }
      final data = await Supabase.instance.client
          .from('listings')
          .select()
          .eq('status', 'approved')
          .gt('expires_at', DateTime.now().toUtc())
          .eq('type', 'Vehicle')
          .range(0, _pageSize - 1)
          .order('created_at', ascending: false);
      setState(() {
        vehicles = data;
        _hasMore = data.length >= _pageSize;
        loading = false;
      });
      if (data.isNotEmpty) CacheService.set(cacheKey, data);
    } catch (e) {
      if (mounted) setState(() { loading = false; error = true; });
    }
  }

  Future<void> loadMore() async {
    if (_loadingMore || !_hasMore) return;
    setState(() { _loadingMore = true; });
    try {
      _page++;
      final offset = _page * _pageSize;
      final data = await Supabase.instance.client
          .from('listings')
          .select()
          .eq('status', 'approved')
          .gt('expires_at', DateTime.now().toUtc())
          .eq('type', 'Vehicle')
          .range(offset, offset + _pageSize - 1)
          .order('created_at', ascending: false);
      setState(() {
        vehicles.addAll(data);
        _hasMore = data.length >= _pageSize;
        _loadingMore = false;
      });
    } catch (e) {
      if (mounted) setState(() { _loadingMore = false; _page--; });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (error) {
    return Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: Text(Provider.of<LanguageProvider>(context).tr('vehicles')),
          backgroundColor: const Color(0xFF2563EB),
          foregroundColor: Colors.white,
        ),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.cloud_off, size: 60, color: Colors.grey),
              const SizedBox(height: 12),
              Text(Provider.of<LanguageProvider>(context).tr('failed_to_load')),
              const SizedBox(height: 16),
              ElevatedButton(onPressed: loadVehicles, child: Text(Provider.of<LanguageProvider>(context).tr('retry'))),
            ],
          ),
        ),
      );
    }
    final filteredVehicles =
      selectedCity == 'All Cities'
          ? vehicles
          : vehicles.where((vehicle) {
              return (vehicle['district'] ?? '').toString().toLowerCase() == selectedCity.toLowerCase();
            }).toList();
    final filteredFeatured =
      selectedCity == 'All Cities'
          ? featured
          : featured.where((item) {
              return (item['district'] ?? '').toString().toLowerCase() == selectedCity.toLowerCase();
            }).toList();
    final displayList = <dynamic>[
      ...filteredFeatured,
      ...filteredVehicles.where((v) => v['featured'] != true),
    ];
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Text(Provider.of<LanguageProvider>(context).tr('vehicles')),
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          const SizedBox(height: 10),
          SizedBox(
            height: 45,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                cityChip('All Cities'),
                cityChip('Balrampur'),
                cityChip('Tulsipur'),
                cityChip('Utraula'),
                cityChip('Pachperwa'),
              ],
            ),
          ),
          Expanded(
            child: displayList.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.location_off, size: 60, color: Colors.grey),
                        const SizedBox(height: 12),
                        Text(Provider.of<LanguageProvider>(context).tr('no_listings_found'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 6),
                        Text(Provider.of<LanguageProvider>(context).tr('be_first_add')),
                      ],
                    ),
                  )
                : ListView.builder(
                    itemCount: displayList.length + (_hasMore ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (index == displayList.length) {
                        return Padding(
                          padding: const EdgeInsets.all(16),
                          child: _loadingMore
                              ? const Center(child: CircularProgressIndicator())
                              : SizedBox(width: double.infinity, child: ElevatedButton(onPressed: loadMore, child: Text(Provider.of<LanguageProvider>(context).tr('load_more')))),
                        );
                      }
                      final vehicle = displayList[index];
                      return Card(
                        margin: const EdgeInsets.all(10),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () {
                            Navigator.push(context, MaterialPageRoute(builder: (_) => ListingDetailsScreen(listing: vehicle)));
                          },
                          child: Stack(
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (vehicle['image_url'] != null && vehicle['image_url'].toString().isNotEmpty)
                                    CachedNetworkImage(
                                      imageUrl: thumbnailUrl(vehicle['image_url']),
                                      height: 120,
                                      width: double.infinity,
                                      fit: BoxFit.cover,
                                      placeholder: (_, _) => const ImagePlaceholder(),
                                      errorWidget: (context, _, _) => const Center(child: Icon(Icons.image, color: Colors.grey)),
                                    ),
                                  Padding(
                                    padding: const EdgeInsets.all(12),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(vehicle['title'] ?? '', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                                        const SizedBox(height: 6),
                                        RatingBadge(listing: vehicle),
                                        const SizedBox(height: 6),
                                        Text(vehicle['location'] ?? ''),
                                        const SizedBox(height: 6),
                                        Text(
                                          vehicle['price']?.toString().trim().isNotEmpty == true
                                              ? '\u20B9${vehicle['price']}'
                                              : Provider.of<LanguageProvider>(context).tr('contact_for_pricing'),
                                          style: const TextStyle(color: Color(0xFF16A34A), fontWeight: FontWeight.bold),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              if (vehicle['featured'] == true)
                                Positioned(top: 0, left: 0, child: GoldenStrip(label: Provider.of<LanguageProvider>(context).tr('featured_badge'))),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget cityChip(String city) {
    final selected = selectedCity == city;
    final label = city == 'All Cities'
        ? Provider.of<LanguageProvider>(context).tr('all_cities')
        : city;
    return Padding(
      padding: const EdgeInsets.only(left: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) { setState(() { selectedCity = city; }); },
      ),
    );
  }
}
