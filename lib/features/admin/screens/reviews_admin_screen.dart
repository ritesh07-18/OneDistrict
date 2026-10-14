import 'package:flutter/material.dart';
import 'package:onedistrict/core/widgets/one_district_shimmer_skeleton.dart';
import 'package:provider/provider.dart';
import 'package:onedistrict/l10n/language_provider.dart';
import 'package:onedistrict/features/listings/services/review_service.dart';

class ReviewsAdminScreen extends StatefulWidget {
  const ReviewsAdminScreen({super.key});

  @override
  State<ReviewsAdminScreen> createState() => _ReviewsAdminScreenState();
}

class _ReviewsAdminScreenState extends State<ReviewsAdminScreen> {
  List<Map<String, dynamic>> reviews = [];
  bool loading = true;

  @override
  void initState() {
    super.initState();
    loadReviews();
  }

  Future<void> loadReviews({bool silent = false}) async {
    if (!silent) setState(() => loading = true);
    try {
      final data = await ReviewService.getAllReviews();
      if (mounted) setState(() { reviews = data; loading = false; });
    } catch (e) {
      if (mounted) {
        setState(() => loading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(duration: const Duration(seconds: 3), content: Text(Provider.of<LanguageProvider>(context, listen: false).trWith('failed_load_reviews', {'error': Provider.of<LanguageProvider>(context, listen: false).tr('error_generic')}))),
        );
      }
    }
  }

  Future<void> deleteReview(int id) async {
    final tr = Provider.of<LanguageProvider>(context, listen: false).tr;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('delete_review')),
        content: Text(tr('delete_this_review_confirm')),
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
    try {
      final success = await ReviewService.deleteReview(id);
      if (!mounted) return;
      if (success) {
        loadReviews(silent: true);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(duration: const Duration(seconds: 3), content: Text(tr('review_deleted'))),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(duration: const Duration(seconds: 3), content: Text(tr('failed_delete_review'))),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(duration: const Duration(seconds: 3), content: Text(tr('failed_delete_review'))),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final tr = Provider.of<LanguageProvider>(context).tr;
    return Scaffold(
      appBar: AppBar(
        title: Text(tr('reviews_ratings')),
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
      ),
      body: loading
          ? OneDistrictShimmerSkeleton.list()
          : reviews.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.reviews, size: 60, color: Colors.grey),
                      const SizedBox(height: 12),
                      Text(tr('no_reviews'), style: const TextStyle(fontSize: 18)),
                    ],
                  ),
                )
              : ListView.builder(
                  itemCount: reviews.length,
                  itemBuilder: (context, index) {
                    final review = reviews[index];
                    final listing = review['listing'] ?? {};
                    return Card(
                      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    listing['title']?.toString() ?? tr('unknown_listing'),
                                    style: const TextStyle(fontWeight: FontWeight.bold),
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.delete, color: Colors.red, size: 20),
                                  onPressed: () => deleteReview(review['id']),
                                ),
                              ],
                            ),
                            Text(trWith('listing_type', {'type': listing['type'] ?? ''}),
                                style: const TextStyle(color: Colors.grey, fontSize: 12)),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: List.generate(5, (i) {
                                    return Icon(
                                      i < (review['rating'] ?? 0) ? Icons.star : Icons.star_border,
                                      color: Colors.amber,
                                      size: 18,
                                    );
                                  }),
                                ),
                                const SizedBox(width: 6),
                                Text('${review['rating'] ?? 0}/5',
                                    style: const TextStyle(color: Colors.amber, fontWeight: FontWeight.bold)),
                              ],
                            ),
                            if (review['comment']?.toString().isNotEmpty == true) ...[
                              const SizedBox(height: 4),
                              Text(review['comment'] ?? ''),
                            ],
                            const SizedBox(height: 4),
                            Text(
                              tr('by_anonymous'),
                              style: const TextStyle(color: Colors.grey, fontSize: 11),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
    );
  }

  String Function(String, Map<String, String>) get trWith => Provider.of<LanguageProvider>(context).trWith;
}
