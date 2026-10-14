import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:onedistrict/features/listings/screens/listing_details_screen.dart';
import 'package:onedistrict/app/app_router.dart';
import 'package:provider/provider.dart';
import 'package:onedistrict/l10n/language_provider.dart';
import 'package:onedistrict/core/cache/cache_service.dart';
import 'package:onedistrict/core/widgets/listing_tile_card.dart';
import 'package:onedistrict/core/widgets/one_district_shimmer_skeleton.dart';
import 'package:onedistrict/core/widgets/one_district_three_dot_loader.dart';
import 'package:onedistrict/core/widgets/responsive_content.dart';
import 'package:onedistrict/features/location/providers/user_location_provider.dart';
import 'package:onedistrict/features/location/utils/nearby.dart';
import 'package:onedistrict/features/location/widgets/nearby_bar.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  List<dynamic> listings = [];
  List<dynamic> featured = [];
  bool loading = true;
  bool error = false;
  String searchText = '';
  int _page = 0;
  bool _loadingMore = false;
  bool _hasMore = true;
  static const int _pageSize = 20;
  Timer? _searchDebounce;
  bool searching = false;
  List<dynamic> searchResults = [];

  @override
  void initState() {
    super.initState();
    loadListings();
    loadFeatured();
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    super.dispose();
  }

  Future<void> loadFeatured() async {
    try {
      final data = await Supabase.instance.client
          .from('listings')
          .select()
          .eq('status', 'approved')
          .gt('expires_at', DateTime.now().toUtc())
          .eq('featured', true)
          .order('created_at', ascending: false)
          .limit(10);
      if (mounted) setState(() { featured = data; });
    } catch (_) {}
  }

  Future<void> loadListings() async {
    setState(() { loading = true; error = false; _page = 0; _hasMore = true; });
    try {
      final cacheKey = 'search_all';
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

  Future<void> _runSearch(String value) async {
    final q = value.trim();
    if (q.isEmpty) {
      if (mounted) setState(() { searchResults = []; searching = false; });
      return;
    }
    setState(() { searching = true; });
    try {
      final data = await Supabase.instance.client
          .rpc('search_listings', params: {'search_query': q});
      if (mounted) {
        setState(() {
          searchResults = List<dynamic>.from(data);
          searching = false;
        });
      }
    } catch (_) {
      if (mounted) {
        final lq = q.toLowerCase();
        setState(() {
          searchResults = listings.where((l) {
            final title = (l['title'] ?? '').toString().toLowerCase();
            final location = (l['location'] ?? '').toString().toLowerCase();
            final type = (l['type'] ?? '').toString().toLowerCase();
            final category = (l['category'] ?? '').toString().toLowerCase();
            return title.contains(lq) ||
                location.contains(lq) ||
                type.contains(lq) ||
                category.contains(lq);
          }).where((l) => l['featured'] != true).toList();
          searching = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return OneDistrictShimmerSkeleton.listingList();
    }
    if (error) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: Text(Provider.of<LanguageProvider>(context).tr('search')),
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
    final isSearching = searchText.trim().isNotEmpty;
    final query = searchText.toLowerCase();
    final filteredFeatured = featured.where((listing) {
      if (!isSearching) return true;
      final title = (listing['title'] ?? '').toString().toLowerCase();
      final location = (listing['location'] ?? '').toString().toLowerCase();
      final type = (listing['type'] ?? '').toString().toLowerCase();
      final category = (listing['category'] ?? '').toString().toLowerCase();
      return title.contains(query) ||
          location.contains(query) ||
          type.contains(query) ||
          category.contains(query);
    }).toList();

    final searchBody = isSearching
        ? searchResults.where((l) => l['featured'] != true).toList()
        : listings.where((l) => l['featured'] != true).toList();

    final userLoc = Provider.of<UserLocationProvider>(context).location;
    final nearbyActive = !isSearching && userLoc != null;

    final displayList = <dynamic>[
      ...(nearbyActive ? Nearby.filter(filteredFeatured, userLoc) : filteredFeatured),
      ...(nearbyActive ? Nearby.filter(searchBody, userLoc) : searchBody),
    ];

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Text(Provider.of<LanguageProvider>(context).tr('search')),
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: ResponsiveContent(
              maxWidth: 900,
              child: TextField(
                onChanged: (value) {
                  setState(() { searchText = value; });
                  _searchDebounce?.cancel();
                  _searchDebounce =
                      Timer(const Duration(milliseconds: 350), () => _runSearch(value));
                },
                decoration: InputDecoration(
                  hintText: Provider.of<LanguageProvider>(context).tr('search_hint'),
                  prefixIcon: const Icon(Icons.search),
                  border: const OutlineInputBorder(),
                ),
              ),
            ),
          ),
          const NearbyBar(),
          Expanded(
            child: displayList.isEmpty
                ? (searching
                    ? OneDistrictShimmerSkeleton.listingList()
                    : Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.search_off, size: 60, color: Colors.grey),
                            const SizedBox(height: 12),
                            Text(Provider.of<LanguageProvider>(context).tr('no_results'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                            const SizedBox(height: 6),
                            Text(Provider.of<LanguageProvider>(context).tr('try_another')),
                          ],
                        ),
                      ))
                : isDesktop
                    ? Column(
                        children: [
                          Expanded(
                            child: GridView.builder(
                              padding: const EdgeInsets.all(16),
                              gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                                maxCrossAxisExtent: 460,
                                mainAxisExtent: ListingTileCard.heightFor(context),
                                crossAxisSpacing: 12,
                                mainAxisSpacing: 12,
                              ),
                              itemCount: displayList.length,
                              itemBuilder: (context, index) =>
                                  _resultCard(context, displayList[index]),
                            ),
                          ),
                          if (_hasMore && !isSearching)
                            Padding(
                              padding: const EdgeInsets.all(16),
                              child: _loadingMore
                                  ? const Center(child: OneDistrictThreeDotLoader())
                                  : ResponsiveContent(
                                      maxWidth: 420,
                                      child: SizedBox(
                                        width: double.infinity,
                                        child: ElevatedButton(
                                          onPressed: loadMore,
                                          child: Text(Provider.of<LanguageProvider>(context).tr('load_more')),
                                        ),
                                      ),
                                    ),
                            ),
                        ],
                      )
                    : ListView.builder(
                    itemCount: displayList.length + ((_hasMore && !isSearching) ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (index == displayList.length) {
                        return Padding(
                          padding: const EdgeInsets.all(16),
                          child: _loadingMore
                              ? const Center(child: OneDistrictThreeDotLoader())
                              : SizedBox(width: double.infinity, child: ElevatedButton(onPressed: loadMore, child: Text(Provider.of<LanguageProvider>(context).tr('load_more')))),
                        );
                      }
                      return _resultCard(context, displayList[index]);
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _resultCard(BuildContext context, dynamic listing) {
    return ListingTileCard(
      listing: listing,
      onTap: () {
        odPush(context, ListingDetailsScreen(listing: listing),
            location: OdRoutes.listingDetail(listing['id']));
      },
    );
  }

  bool get isDesktop =>
      kIsWeb &&
      MediaQuery.sizeOf(context).width >= ResponsiveLayout.desktopWidth;
}
