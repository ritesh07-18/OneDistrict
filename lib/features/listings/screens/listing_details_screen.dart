import 'package:flutter/material.dart';
import 'dart:async';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:provider/provider.dart';
import 'package:onedistrict/l10n/language_provider.dart';
import 'package:onedistrict/core/utils/image_utils.dart';
import 'package:onedistrict/core/utils/contact_utils.dart';
import 'package:onedistrict/features/auth/utils/auth_gate.dart';
import 'package:onedistrict/features/listings/services/review_service.dart';
import 'package:onedistrict/features/listings/services/contact_event_service.dart';
import 'package:onedistrict/core/widgets/listing_network_image.dart';
import 'package:onedistrict/core/widgets/one_district_shimmer_skeleton.dart';
import 'package:onedistrict/core/widgets/responsive_content.dart';
import 'package:onedistrict/features/location/utils/map_links.dart';
import 'package:onedistrict/features/location/constants/map_constants.dart';
import 'package:onedistrict/features/location/services/google_geocoding_service.dart';
import 'package:onedistrict/features/location/widgets/location_map_preview.dart';
import 'package:onedistrict/core/utils/seo_tags.dart';
import 'package:onedistrict/core/utils/page_seo.dart';

class ListingDetailsScreen extends StatefulWidget {
  final Map<String, dynamic> listing;

  const ListingDetailsScreen({
    super.key,
    required this.listing,
  });

  @override
  State<ListingDetailsScreen> createState() =>
      _ListingDetailsScreenState();
}

class _ListingDetailsScreenState
    extends State<ListingDetailsScreen> {
  static final RegExp _priceExclusion = RegExp(
    r'contact|calling|call for|price on request|na$',
    caseSensitive: false,
  );

  List<Map<String, dynamic>> reviews = [];
  double avgRating = 0;
  bool reviewsLoading = true;

  /// A geocoded point for listings saved without map coordinates, resolved
  /// once from their free-text address so the map + directions still work.
  LatLng? _resolvedPoint;

  String Function(String) get tr => Provider.of<LanguageProvider>(context).tr;

  @override
  void initState() {
    super.initState();
    final listingSeo = PageSeo.listingDetail(widget.listing);
    seo.set(
      title: listingSeo.title,
      description: listingSeo.description,
      keywords: listingSeo.keywords,
    );
    incrementViews();
    loadReviews();
    resolveAddress();
  }

  /// Older listings carry only a free-text address ("beside CMS School").
  /// Geocode it to the nearest matching place so the pin and "Get directions"
  /// point at the real location, then cache the result for next time.
  ///
  /// Stored pins outside Balrampur district are treated as missing (bad
  /// legacy geocodes) and re-resolved against the district.
  Future<void> resolveAddress() async {
    final storedLat = (widget.listing['latitude'] as num?)?.toDouble();
    final storedLng = (widget.listing['longitude'] as num?)?.toDouble();
    if (MapConstants.withinDistrict(storedLat, storedLng)) return;

    final query = [
      (widget.listing['location'] ?? '').toString().trim(),
      (widget.listing['district'] ?? '').toString().trim(),
    ].where((s) => s.isNotEmpty).join(', ');
    if (query.isEmpty) return;

    final result = await GoogleGeocodingService.resolve(
      query,
      proximity:
          MapConstants.centerForCity(widget.listing['district']?.toString()),
    );
    if (!mounted || result == null) return;
    setState(() => _resolvedPoint = result.point);
    _cacheResolvedPoint(result);
  }

  Future<void> _cacheResolvedPoint(GeocodeResult result) async {
    final id = widget.listing['id'];
    if (id == null) return;
    try {
      await Supabase.instance.client.rpc('cache_listing_coordinates', params: {
        'p_listing_id': id,
        'p_lat': result.point.latitude,
        'p_lng': result.point.longitude,
        'p_address': result.placeName,
      });
    } catch (_) {
      // Caching is best-effort; the pin still works for this session.
    }
  }

  Future<void> incrementViews() async {
    try {
      await Supabase.instance.client.rpc('increment_views', params: {
        'listing_id': widget.listing['id'],
      });
    } catch (_) {
      try {
        await Supabase.instance.client
            .from('listings')
            .update({'views': (widget.listing['views'] ?? 0) + 1})
            .eq('id', widget.listing['id']);
      } catch (e) {
        debugPrint('VIEW ERROR: $e');
      }
    }
  }

  Future<void> loadReviews() async {
    try {
      final data = await ReviewService.getReviewsForListing(widget.listing['id']);
      // The average is derived from the rows we already fetched, so this is a
      // single round-trip instead of two.
      final avg = data.isEmpty
          ? 0.0
          : data.fold<int>(
                  0,
                  (prev, r) => prev + ((r['rating'] as num?)?.toInt() ?? 0),
                ) /
                data.length;
      if (mounted) setState(() { reviews = data; avgRating = avg; reviewsLoading = false; });
    } catch (_) {
      if (mounted) setState(() { reviewsLoading = false; });
    }
  }

  Future<void> makeCall(String phone) async {
    if (!await requireLogin(context)) return;
    if (phone.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(duration: const Duration(seconds: 3), content: Text(tr('phone_not_available'))),
        );
      }
      return;
    }
    await ContactUtils.callPhone(phone);
    ContactEventService.logEvent(
      listingId: widget.listing['id']?.toString() ?? '',
      listingTitle: widget.listing['title']?.toString() ?? '',
      listingType: widget.listing['type']?.toString() ?? '',
      eventType: 'call',
    );
  }

  Future<void> openWhatsApp(String phone) async {
    if (!await requireLogin(context)) return;
    final Uri uri = Uri.parse('https://wa.me/$phone');
    await launchUrl(uri, mode: LaunchMode.externalApplication);
    ContactEventService.logEvent(
      listingId: widget.listing['id']?.toString() ?? '',
      listingTitle: widget.listing['title']?.toString() ?? '',
      listingType: widget.listing['type']?.toString() ?? '',
      eventType: 'whatsapp',
    );
  }

  Map<String, dynamic>? myReview() {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return null;
    for (final r in reviews) {
      if (r['user_id'] == user.id) return r;
    }
    return null;
  }

  void _showReviewDialog({Map<String, dynamic>? review}) {
    final isEditing = review != null;
    int selectedRating = (review?['rating'] as int?) ?? 0;
    final commentController = TextEditingController(text: review?['comment'] ?? '');
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(isEditing ? tr('edit_review') : tr('write_review')),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(5, (i) {
                  return IconButton(
                    icon: Icon(
                      i < selectedRating ? Icons.star : Icons.star_border,
                      color: Colors.amber,
                      size: 28,
                    ),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                    onPressed: () => setDialogState(() => selectedRating = i + 1),
                  );
                }),
              ),
              Text(
                selectedRating == 0 ? tr('rate_hint') : '$selectedRating/5',
                style: const TextStyle(fontSize: 13, color: Colors.grey),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: commentController,
                maxLines: 3,
                decoration: InputDecoration(
                  hintText: tr('share_experience'),
                  border: const OutlineInputBorder(),
                ),
              ),
            ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () { Navigator.pop(ctx); },
              child: Text(tr('cancel')),
            ),
            ElevatedButton(
              onPressed: selectedRating == 0
                  ? null
                  : () async {
                      try {
                        final success = isEditing
                            ? await ReviewService.updateReview(
                                review['id'],
                                selectedRating,
                                commentController.text.trim(),
                              )
                            : await ReviewService.addReview(
                                widget.listing['id'],
                                selectedRating,
                                commentController.text.trim(),
                              );
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(duration: const Duration(seconds: 3), content: Text(success
                                ? (isEditing ? tr('review_updated') : tr('review_submitted'))
                                : tr('failed_submit_review'))),
                          );
                        }
                        if (success && mounted) {
                          loadReviews();
                        }
                      } catch (e) {
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(duration: const Duration(seconds: 3), content: Text(tr('failed_submit_review'))),
                          );
                        }
                      }
                    },
              child: Text(isEditing ? tr('save') : tr('submit')),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _deleteReview(Map<String, dynamic> review) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('delete_review')),
        content: Text(tr('delete_review_confirm')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(tr('cancel')),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tr('delete')),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final success = await ReviewService.deleteReview(review['id']);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(duration: const Duration(seconds: 3), content: Text(success ? tr('review_deleted') : tr('failed_delete_review'))),
      );
      if (success) loadReviews();
    }
  }

  @override
  Widget build(BuildContext context) {
    final phone = widget.listing['phone'] ?? '';
    final user = Supabase.instance.client.auth.currentUser;
    final rawPrice = (widget.listing['price']?.toString() ?? '').trim();
    final hasPrice = rawPrice.isNotEmpty && !_priceExclusion.hasMatch(rawPrice);
    final price = hasPrice
        ? (rawPrice.startsWith('\u20B9') ? rawPrice : '\u20B9$rawPrice')
        : '';
    final images = parseImageUrls(widget.listing['image_url']);
    final storedLat = (widget.listing['latitude'] as num?)?.toDouble();
    final storedLng = (widget.listing['longitude'] as num?)?.toDouble();
    // Pins outside Balrampur district are bad legacy geocodes — hide them
    // instead of showing a map / directions target hundreds of km away.
    final storedInDistrict =
        MapConstants.withinDistrict(storedLat, storedLng);
    final lat = storedInDistrict ? storedLat : _resolvedPoint?.latitude;
    final lng = storedInDistrict ? storedLng : _resolvedPoint?.longitude;
    final hasLocation = MapConstants.withinDistrict(lat, lng);
    // Non-null stand-ins so the map/directions widgets get plain doubles;
    // they are only rendered when hasLocation is true.
    final pinLat = lat ?? MapConstants.districtCenter.latitude;
    final pinLng = lng ?? MapConstants.districtCenter.longitude;
    // Older listings saved before map coordinates existed fall back to a
    // free-text address search so "Get directions" still works.
    final directionsQuery = [
      (widget.listing['location'] ?? '').toString().trim(),
      (widget.listing['district'] ?? '').toString().trim(),
    ].where((s) => s.isNotEmpty).join(', ');

    return Scaffold(
        backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Text(widget.listing['title'] ?? tr('listing')),
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        child: ResponsiveContent(
          maxWidth: 1000,
          child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (images.isNotEmpty)
              Container(
                height: 250,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: _ListingImageCarousel(
                    images: images,
                    infinite: images.length > 1,
                  ),
                ),
              ),
            if (images.isNotEmpty) const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: _cardStyle(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: const Color(0xFF2563EB),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.category, color: Colors.white, size: 14),
                            const SizedBox(width: 4),
                            Text(
                              widget.listing['type']?.toString().isNotEmpty == true
                                  ? Provider.of<LanguageProvider>(context).trCategory(widget.listing['type'])
                                  : tr('general'),
                              style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: const Color(0xFF2563EB).withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.visibility, color: Color(0xFF2563EB), size: 16),
                            const SizedBox(width: 4),
                            Text(
                              Provider.of<LanguageProvider>(context).trWith('views_count', {'views': '${widget.listing['views'] ?? 0}'}),
                              style: const TextStyle(color: Color(0xFF2563EB), fontSize: 12, fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    widget.listing['title'] ?? '',
                    style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, height: 1.25),
                  ),
                  const SizedBox(height: 14),
                  _infoRow(Icons.location_on, widget.listing['location'] ?? tr('location_not_specified')),
                  const SizedBox(height: 10),
                  _infoRow(Icons.location_city, widget.listing['district'] ?? tr('na')),
                  if (hasLocation) ...[
                    const SizedBox(height: 14),
                    LocationMapPreview(
                      latitude: pinLat,
                      longitude: pinLng,
                      height: 170,
                      onTap: () => MapLinks.openPlace(pinLat, pinLng),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      height: 44,
                      child: OutlinedButton.icon(
                        onPressed: () => MapLinks.openDirections(pinLat, pinLng),
                        icon: const Icon(Icons.directions_outlined, size: 18),
                        label: Text(tr('directions')),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF2563EB),
                          side: const BorderSide(color: Color(0xFF2563EB)),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                  ] else if (directionsQuery.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      height: 44,
                      child: OutlinedButton.icon(
                        onPressed: () =>
                            MapLinks.openDirectionsTo(address: directionsQuery),
                        icon: const Icon(Icons.directions_outlined, size: 18),
                        label: Text(tr('directions')),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF2563EB),
                          side: const BorderSide(color: Color(0xFF2563EB)),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                  ],
                  const Divider(height: 30),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF2563EB), Color(0xFF3B82F6)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      price.isNotEmpty ? price : 'Contact for Pricing',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: Colors.white),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: SizedBox(
                          height: 50,
                          child: ElevatedButton.icon(
                            onPressed: () => makeCall(phone),
                            icon: const Icon(Icons.call, size: 20),
                            label: Text(tr('call_now'), style: const TextStyle(fontWeight: FontWeight.w700)),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Color(0xFF16A34A),
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: SizedBox(
                          height: 50,
                          child: OutlinedButton.icon(
                            onPressed: () => openWhatsApp(phone),
                            icon: const Icon(Icons.chat, size: 20),
                            label: Text(tr('whatsapp'), style: const TextStyle(fontWeight: FontWeight.w700)),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Color(0xFF16A34A),
                              side: const BorderSide(color: Color(0xFF16A34A), width: 1.5),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: _cardStyle(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.notes, color: Color(0xFF2563EB), size: 20),
                      const SizedBox(width: 8),
                      Text(tr('description'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    widget.listing['description'] ?? tr('no_description'),
                    style: TextStyle(fontSize: 14, height: 1.6, color: Theme.of(context).colorScheme.onSurface),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF8E1),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFFBC02D).withValues(alpha: 0.6)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.info_outline, color: Color(0xFFF57F17), size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      tr('disclaimer'),
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.5,
                        color: Colors.grey[800],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: _cardStyle(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Row(
                          children: [
                            const Icon(Icons.star, color: Colors.amber, size: 20),
                            const SizedBox(width: 8),
                            const Flexible(
                              child: Text(
                                'Reviews & Ratings',
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (user != null)
                        TextButton.icon(
                          icon: Icon(myReview() == null ? Icons.edit : Icons.rate_review, size: 18),
                          label: Text(myReview() == null ? tr('write') : tr('edit_review')),
                          onPressed: () => _showReviewDialog(review: myReview()),
                        ),
                      if (user == null)
                        TextButton.icon(
                          icon: const Icon(Icons.rate_review, size: 18),
                          label: Text(tr('write')),
                          onPressed: () async {
                            if (!await requireLogin(context)) return;
                            if (!mounted) return;
                            _showReviewDialog(review: myReview());
                          },
                        ),
                    ],
                  ),
                  if (!reviewsLoading && avgRating > 0)
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        children: [
                          Text(avgRating.toStringAsFixed(1), style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
                          const SizedBox(width: 6),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: List.generate(5, (i) {
                              return Icon(
                                i < avgRating.round() ? Icons.star : Icons.star_border,
                                color: Colors.amber, size: 18,
                              );
                            }),
                          ),
                          const SizedBox(width: 6),
                          Text('(${reviews.length})', style: const TextStyle(color: Colors.grey)),
                        ],
                      ),
                    ),
                  const SizedBox(height: 12),
                  if (reviewsLoading)
                    OneDistrictShimmerSkeleton.reviews()
                  else if (reviews.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: Center(child: Text(tr('no_reviews_yet'), style: const TextStyle(color: Colors.grey))),
                    )
                  else
                    ...reviews.map((review) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: List.generate(5, (i) {
                                  return Icon(
                                    i < (review['rating'] ?? 0) ? Icons.star : Icons.star_border,
                                    color: Colors.amber, size: 16,
                                  );
                                }),
                              ),
                              const SizedBox(width: 6),
                              Text('${review['rating'] ?? 0}/5',
                                  style: const TextStyle(color: Colors.amber, fontSize: 13, fontWeight: FontWeight.bold)),
                              const Spacer(),
                              if (user != null && review['user_id'] == user.id) ...[
                                IconButton(
                                  icon: const Icon(Icons.edit_outlined, size: 18, color: Color(0xFF2563EB)),
                                  visualDensity: VisualDensity.compact,
                                  tooltip: tr('edit'),
                                  onPressed: () => _showReviewDialog(review: review),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.delete_outline, size: 18, color: Colors.red),
                                  visualDensity: VisualDensity.compact,
                                  tooltip: tr('delete'),
                                  onPressed: () => _deleteReview(review),
                                ),
                              ],
                            ],
                          ),
                          if (review['comment']?.toString().isNotEmpty == true)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(review['comment'] ?? ''),
                            ),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  tr('anonymous_user'),
                                  style: const TextStyle(color: Colors.grey, fontSize: 11),
                                ),
                              ),
                              Text(
                                review['created_at']?.toString().substring(0, 10) ?? '',
                                style: const TextStyle(color: Colors.grey, fontSize: 11),
                              ),
                            ],
                          ),
                        ],
                      ),
                    )),
                ],
              ),
            ),
          ],
        ),
        ),
      ),
    );
  }

  BoxDecoration _cardStyle() {
    final scheme = Theme.of(context).colorScheme;
    return BoxDecoration(
      color: scheme.surface,
      borderRadius: BorderRadius.circular(20),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.05),
          blurRadius: 12,
          offset: const Offset(0, 4),
        ),
      ],
    );
  }

  Widget _infoRow(IconData icon, String text) {
    return Row(
      children: [
        Icon(icon, color: const Color(0xFF2563EB), size: 18),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: TextStyle(fontSize: 14, color: Theme.of(context).colorScheme.onSurface),
          ),
        ),
      ],
    );
  }
}

/// Auto-rolling image carousel for a listing's detail view.
///
/// When there is more than one image the carousel loops infinitely (swipeable
/// and auto-advancing); a single image is shown statically.
class _ListingImageCarousel extends StatefulWidget {
  const _ListingImageCarousel({required this.images, required this.infinite});

  final List<String> images;
  final bool infinite;

  @override
  State<_ListingImageCarousel> createState() => _ListingImageCarouselState();
}

class _ListingImageCarouselState extends State<_ListingImageCarousel> {
  static const int _loopBase = 50000;
  late final PageController _controller;
  Timer? _timer;
  int _current = 0;

  @override
  void initState() {
    super.initState();
    if (widget.infinite) {
      _controller = PageController(initialPage: _loopBase * widget.images.length);
      _startTimer();
    } else {
      _controller = PageController();
    }
  }

  void _startTimer() {
    _timer?.cancel();
    if (!widget.infinite || widget.images.length <= 1) return;
    _timer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!_controller.hasClients) return;
      _controller.nextPage(
        duration: const Duration(milliseconds: 500),
        curve: Curves.easeInOut,
      );
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final images = widget.images;
    final controller = _controller;
    return Stack(
      fit: StackFit.expand,
      children: [
        PageView.builder(
          controller: controller,
          itemCount: widget.infinite
              ? _loopBase * 2 * images.length
              : images.length,
          onPageChanged: (page) {
            _current = page % images.length;
            if (mounted) setState(() {});
          },
          itemBuilder: (context, index) {
            final imageIndex = index % images.length;
            return ListingNetworkImage(
              imageUrl: images[imageIndex],
              fit: BoxFit.contain,
              reqWidth: 800,
              reqHeight: 800,
              resize: 'contain',
              placeholderIcon: Icons.image_outlined,
              errorIcon: Icons.image,
            );
          },
        ),
        if (widget.infinite && images.length > 1)
          Positioned(
            bottom: 8,
            left: 0,
            right: 0,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < images.length; i++)
                  Container(
                    width: 8,
                    height: 8,
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: i == _current ? Colors.white : Colors.white54,
                    ),
                  ),
              ],
            ),
          ),
        if (widget.infinite && images.length > 1)
          Positioned(
            top: 8,
            right: 8,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: Colors.black54,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                '${(_current % images.length) + 1}/${images.length}',
                style: const TextStyle(color: Colors.white, fontSize: 12),
              ),
            ),
          ),
      ],
    );
  }
}
