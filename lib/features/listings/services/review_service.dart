import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:onedistrict/core/cache/cache_service.dart';

class ReviewService {
  static int _toInt(Object? value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.parse(value.toString());
  }

  static Future<List<Map<String, dynamic>>> getReviewsForListing(Object? listingId) async {
    final data = await Supabase.instance.client
        .from('listing_reviews')
        .select()
        .eq('listing_id', _toInt(listingId))
        .order('created_at', ascending: false);
    return data.map((e) => Map<String, dynamic>.from(e)).toList();
  }

  static Future<List<Map<String, dynamic>>> getAllReviews() async {
    final data = await Supabase.instance.client
        .from('listing_reviews')
        .select('*, listing:listing_id(title, type)')
        .order('created_at', ascending: false);
    return data.map((e) => Map<String, dynamic>.from(e)).toList();
  }

  static Future<bool> addReview(Object? listingId, int rating, String comment) async {
    try {
      final user = Supabase.instance.client.auth.currentUser;
      if (user == null) return false;
      await Supabase.instance.client.from('listing_reviews').insert({
        'listing_id': _toInt(listingId),
        'user_id': user.id,
        'user_email': user.email ?? '',
        'rating': rating,
        'comment': comment,
      });
      _invalidateListingCaches();
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> updateReview(int reviewId, int rating, String comment) async {
    try {
      await Supabase.instance.client.from('listing_reviews').update({
        'rating': rating,
        'comment': comment,
      }).eq('id', reviewId);
      _invalidateListingCaches();
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> deleteReview(int reviewId) async {
    try {
      final data = await Supabase.instance.client
          .rpc('delete_review', params: {'review_id': reviewId});
      if (data == true) {
        _invalidateListingCaches();
        return true;
      }
    } catch (e) {
      debugPrint('delete_review RPC error: $e');
    }
    try {
      final deleted = await Supabase.instance.client
          .from('listing_reviews')
          .delete()
          .eq('id', reviewId);
      if (deleted.isNotEmpty) {
        _invalidateListingCaches();
        return true;
      }
      return false;
    } catch (e) {
      debugPrint('delete_review fallback error: $e');
      return false;
    }
  }

  static Future<double> getAverageRating(Object? listingId) async {
    final data = await Supabase.instance.client
        .from('listing_reviews')
        .select('rating')
        .eq('listing_id', _toInt(listingId));
    if (data.isEmpty) return 0;
    final sum = data.fold<int>(0, (prev, e) => prev + ((e['rating'] as num).toInt()));
    return sum / data.length;
  }

  static void _invalidateListingCaches() {
    for (final prefix in [
      'home_featured',
      'search_all',
      'category_',
      'properties_all',
      'vehicles_all',
      'services_all',
      'businesses_all',
    ]) {
      CacheService.invalidateByPrefix(prefix);
    }
  }
}
