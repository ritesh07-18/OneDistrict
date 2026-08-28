import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../cache/cache_service.dart';

class BannerService {
  /// Cache key used by the home screen to remember the banner list.
  static const String _bannerCacheKey = 'home_banners';

  static void _invalidateBannerCache() {
    CacheService.invalidate(_bannerCacheKey);
  }

  static Future<List<Map<String, dynamic>>> getBanners() async {
    final data = await Supabase.instance.client
        .from('banners')
        .select()
        .eq('active', true)
        .order('sort_order', ascending: true);
    return data.map((e) => Map<String, dynamic>.from(e)).toList();
  }

  static Future<List<Map<String, dynamic>>> getAllBanners() async {
    final data = await Supabase.instance.client
        .from('banners')
        .select()
        .order('sort_order', ascending: true);
    return data.map((e) => Map<String, dynamic>.from(e)).toList();
  }

  static Future<Map<String, dynamic>> addBanner(File imageFile, {String? title, String? linkUrl}) async {
    final bytes = await imageFile.readAsBytes();
    final hash = sha256.convert(bytes).toString();
    final fileName = 'banners/$hash.jpg';

    await Supabase.instance.client.storage
        .from('listings')
        .upload(fileName, imageFile, fileOptions: const FileOptions(upsert: true));

    final imageUrl = Supabase.instance.client.storage
        .from('listings')
        .getPublicUrl(fileName);

    final existing = await Supabase.instance.client
        .from('banners')
        .select('id, sort_order')
        .order('sort_order', ascending: false)
        .limit(1);

    final nextOrder = existing.isNotEmpty ? ((existing.first['sort_order'] ?? 0) as num) + 1 : 1;

    final row = await Supabase.instance.client.from('banners').insert({
      'image_url': imageUrl,
      'title': title ?? '',
      'link_url': linkUrl ?? '',
      'sort_order': nextOrder,
      'active': true,
    }).select().single();

    _invalidateBannerCache();
    return Map<String, dynamic>.from(row);
  }

  static Future<void> removeBanner(int id) async {
    await Supabase.instance.client.from('banners').delete().eq('id', id);
    _invalidateBannerCache();
  }

  static Future<void> toggleBannerActive(int id, bool active) async {
    await Supabase.instance.client.from('banners').update({'active': active}).eq('id', id);
    _invalidateBannerCache();
  }

  static Future<void> updateBannerOrder(int id, int newOrder) async {
    await Supabase.instance.client.from('banners').update({'sort_order': newOrder}).eq('id', id);
    _invalidateBannerCache();
  }
}
