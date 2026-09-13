import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:provider/provider.dart';
import '../../language_provider.dart';
import '../listings/listing_details_screen.dart';
import '../../core/cache/cache_service.dart';
import '../../core/utils/image_utils.dart';
import '../../core/widgets/featured_widgets.dart';
import '../../core/widgets/rating_badge.dart';
import '../../core/widgets/image_placeholder.dart';
import '../../core/widgets/responsive_content.dart';
import '../../core/constants/categories.dart';
import 'package:cached_network_image/cached_network_image.dart';

class CategoryListingsScreen extends StatefulWidget {
  final String category;

  const CategoryListingsScreen({super.key, required this.category});

  @override
  State<CategoryListingsScreen> createState() => _CategoryListingsScreenState();
}

class _CategoryListingsScreenState extends State<CategoryListingsScreen> {
  List<dynamic> listings = [];
  List<dynamic> featured = [];
  bool loading = true;
  bool error = false;
  String selectedCity = 'All Cities';
  int _page = 0;
  bool _loadingMore = false;
  bool _hasMore = true;
  static const int _pageSize = 20;

  String get _orFilter => categoryOrFilter(widget.category);

  String get _cachePrefix => 'category_${widget.category.toLowerCase()}_';

  @override
  void initState() {
    super.initState();
    loadFeatured();
    loadListings();
  }

  Future<void> loadFeatured() async {
    try {
      final data = await Supabase.instance.client
          .from('listings')
          .select()
          .eq('status', 'approved')
          .gt('expires_at', DateTime.now().toUtc())
          .eq('featured', true)
          .or(_orFilter)
          .order('created_at', ascending: false)
          .limit(10);
      if (mounted) setState(() { featured = data; });
    } catch (_) {}
  }

  Future<void> loadListings() async {
    setState(() { loading = true; error = false; _page = 0; _hasMore = true; });
    try {
      final cacheKey = '${_cachePrefix}all';
      final cached = CacheService.get(cacheKey);
      if (cached != null) {
        setState(() { listings = cached; loading = false; });
        return;
      }
      final data = await Supabase.instance.client
          .from('listings')
          .select()
          .eq('status', 'approved')
          .gt('expires_at', DateTime.now().toUtc())
          .or(_orFilter)
          .range(0, _pageSize - 1)
          .order('created_at', ascending: false);
      setState(() {
        listings = data;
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
          .or(_orFilter)
          .range(offset, offset + _pageSize - 1)
          .order('created_at', ascending: false);
      setState(() {
        listings.addAll(data);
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
      return Scaffold(
        appBar: AppBar(
          title: Text(Provider.of<LanguageProvider>(context).trCategory(widget.category)),
          backgroundColor: const Color(0xFF2563EB),
          foregroundColor: Colors.white,
        ),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    if (error) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: Text(Provider.of<LanguageProvider>(context).trCategory(widget.category)),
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
              ElevatedButton(onPressed: loadListings, child: Text(Provider.of<LanguageProvider>(context).tr('retry'))),
            ],
          ),
        ),
      );
    }
    final filteredListings =
        selectedCity == 'All Cities'
            ? listings
            : listings.where((listing) {
                return (listing['district'] ?? '').toString().toLowerCase() == selectedCity.toLowerCase();
              }).toList();
    final filteredFeatured =
        selectedCity == 'All Cities'
            ? featured
            : featured.where((item) {
                return (item['district'] ?? '').toString().toLowerCase() == selectedCity.toLowerCase();
              }).toList();
    final displayList = <dynamic>[
      ...filteredFeatured,
      ...filteredListings.where((l) => l['featured'] != true),
    ];
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Text(Provider.of<LanguageProvider>(context).trCategory(widget.category)),
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
      ),
      body: ResponsiveContent(
        maxWidth: 1200,
        child: Column(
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
                      final listing = displayList[index];
                      return Card(
                        margin: const EdgeInsets.all(10),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () {
                            Navigator.push(context, MaterialPageRoute(builder: (_) => ListingDetailsScreen(listing: listing)));
                          },
                          child: Stack(
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (listing['image_url'] != null && listing['image_url'].toString().isNotEmpty)
                                    CachedNetworkImage(
                                      imageUrl: thumbnailUrl(listing['image_url']),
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
                                        Text(listing['title'] ?? '', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                                        const SizedBox(height: 6),
                                        RatingBadge(listing: listing),
                                        const SizedBox(height: 6),
                                        Text(listing['location'] ?? ''),
                                        if (listing['price']?.toString().trim().isNotEmpty == true) ...[
                                          const SizedBox(height: 6),
                                          Text('\u20B9${listing['price']}', style: const TextStyle(color: Color(0xFF16A34A), fontWeight: FontWeight.bold, fontSize: 16)),
                                        ],
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              if (listing['featured'] == true)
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
