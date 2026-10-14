import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:provider/provider.dart';
import 'package:onedistrict/l10n/language_provider.dart';
import 'package:onedistrict/features/listings/screens/listing_details_screen.dart';
import 'package:onedistrict/app/app_router.dart';
import 'package:onedistrict/core/cache/cache_service.dart';
import 'package:onedistrict/core/widgets/listing_tile_card.dart';
import 'package:onedistrict/core/widgets/responsive_content.dart';
import 'package:onedistrict/core/widgets/one_district_shimmer_skeleton.dart';
import 'package:onedistrict/core/widgets/one_district_three_dot_loader.dart';
import 'package:onedistrict/core/constants/categories.dart';
import 'package:onedistrict/features/location/providers/user_location_provider.dart';
import 'package:onedistrict/features/location/utils/nearby.dart';
import 'package:onedistrict/features/location/widgets/nearby_bar.dart';
import 'package:onedistrict/core/utils/seo_tags.dart';
import 'package:onedistrict/core/utils/page_seo.dart';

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
  int _page = 0;
  bool _loadingMore = false;
  bool _hasMore = true;
  static const int _pageSize = 20;

  String get _orFilter => categoryOrFilter(widget.category);

  String get _cachePrefix => 'category_${widget.category.toLowerCase()}_';

  @override
  void initState() {
    super.initState();
    final categorySeo = PageSeo.categoryDetail(widget.category);
    seo.set(
      title: categorySeo.title,
      description: categorySeo.description,
      keywords: categorySeo.keywords,
    );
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
        body: OneDistrictShimmerSkeleton.listingList(),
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
    final userLoc = Provider.of<UserLocationProvider>(context).location;
    final filteredListings = Nearby.filter(listings, userLoc);
    final filteredFeatured = Nearby.filter(featured, userLoc);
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
          const NearbyBar(),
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
                              ? const Center(child: OneDistrictThreeDotLoader())
                              : SizedBox(width: double.infinity, child: ElevatedButton(onPressed: loadMore, child: Text(Provider.of<LanguageProvider>(context).tr('load_more')))),
                        );
                      }
                      final listing = displayList[index];
                      return ListingTileCard(
                        listing: listing,
                        margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        onTap: () {
                          odPush(context, ListingDetailsScreen(listing: listing),
                              location: OdRoutes.listingDetail(listing['id']));
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
      ),
    );
  }
}
