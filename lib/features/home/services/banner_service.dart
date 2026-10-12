import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:onedistrict/core/cache/cache_service.dart';

/// Single source of truth for home-screen banner data.
///
/// All admin banner CRUD goes through here, and the Home Screen reads the
/// active banners through [getBanners]. The `banners` table in Supabase is
/// the source of truth — there is no hardcoded banner list anywhere.
class BannerService {
  /// Cache key used by the home screen to remember the banner list.
  static const String _bannerCacheKey = 'home_banners';

  /// Storage bucket that holds banner images (reused from the listings
  /// bucket — no separate bucket is created).
  static const String storageBucket = 'listings';

  /// Folder (within the bucket) where banner images live.
  static const String storageFolder = 'banners';

  /// Optional, documented cap that guards storage usage. The Home carousel is
  /// fully dynamic — 1, 2, 4, 10 or more active banners all display and sort
  /// correctly. Raise this number if you want to allow more banners.
  static const int maxBanners = 20;

  /// Hard upper size bound for a single banner image.
  static const int maxBytes = 10 * 1024 * 1024;

  static void _invalidateBannerCache() {
    CacheService.invalidate(_bannerCacheKey);
  }

  /// Active banners only, already in admin-defined order. Used by the Home
  /// Screen and safe for any role thanks to RLS.
  static Future<List<Map<String, dynamic>>> getBanners() async {
    final data = await Supabase.instance.client
        .from('banners')
        .select()
        .eq('active', true)
        .order('sort_order', ascending: true);
    return data.map((e) => Map<String, dynamic>.from(e)).toList();
  }

  /// Every banner (active + inactive) for the admin Banner Manager.
  static Future<List<Map<String, dynamic>>> getAllBanners() async {
    final data = await Supabase.instance.client
        .from('banners')
        .select()
        .order('sort_order', ascending: true);
    return data.map((e) => Map<String, dynamic>.from(e)).toList();
  }

  /// Adds a banner: validates + uploads the image bytes to storage, then
  /// inserts the row into `banners` (active by default, ordered at the end).
  ///
  /// If the database insert fails, the just-uploaded storage object is removed
  /// again so no orphaned image is left behind (unless another banner row
  /// still references it).
  static Future<Map<String, dynamic>> addBanner(
    Uint8List imageBytes, {
    String? title,
    String? linkUrl,
    String? linkType,
    String? eventId,
  }) async {
    if (imageBytes.isEmpty) {
      throw const FormatException('Empty image file');
    }
    if (imageBytes.length > maxBytes) {
      throw const FormatException('Image too large (max 10 MB)');
    }

    final hash = sha256.convert(imageBytes).toString();
    final objectPath = '$storageFolder/$hash.jpg';

    await Supabase.instance.client.storage
        .from(storageBucket)
        .uploadBinary(objectPath, imageBytes,
            fileOptions: const FileOptions(upsert: true, cacheControl: '31536000'));

    final imageUrl = Supabase.instance.client.storage
        .from(storageBucket)
        .getPublicUrl(objectPath);

    try {
      final existing = await Supabase.instance.client
          .from('banners')
          .select('id, sort_order')
          .order('sort_order', ascending: false)
          .limit(1);

      final nextOrder = existing.isNotEmpty ? ((existing.first['sort_order'] ?? 0) as num) + 1 : 1;

      final row = await Supabase.instance.client.from('banners').insert({
        'image_url': imageUrl,
        'title': title?.trim() ?? '',
        'link_url': linkUrl?.trim() ?? '',
        'link_type': linkType ?? 'url',
        'event_id': eventId?.isEmpty == true ? null : eventId,
        'sort_order': nextOrder,
        'active': true,
      }).select().single();

      _invalidateBannerCache();
      return Map<String, dynamic>.from(row);
    } catch (_) {
      // Safely clean up the upload. If another banner row already points at
      // this same image (hash dedup), keep the object for that banner.
      try {
        final refs = await Supabase.instance.client
            .from('banners')
            .select('id')
            .eq('image_url', imageUrl)
            .limit(1);
        if (refs.isEmpty) {
          await Supabase.instance.client.storage
              .from(storageBucket)
              .remove([objectPath]);
        }
      } catch (_) {}
      rethrow;
    }
  }

  /// Permanently deletes a banner: verified database delete + storage object
  /// cleanup (only when no other banner still references the image).
  static Future<void> removeBanner(int id) async {
    final before = await Supabase.instance.client
        .from('banners')
        .select('id, image_url')
        .eq('id', id)
        .maybeSingle();
    if (before == null) return;

    final removed = await Supabase.instance.client
        .from('banners')
        .delete()
        .eq('id', id)
        .select('id');
    if (removed.isEmpty) {
      throw StateError('No banner deleted (RLS or missing row)');
    }
    _invalidateBannerCache();

    final imageUrl = before['image_url']?.toString();
    if (imageUrl == null || imageUrl.isEmpty) return;
    try {
      final refs = await Supabase.instance.client
          .from('banners')
          .select('id')
          .eq('image_url', imageUrl)
          .limit(1);
      if (refs.isEmpty) {
        final objectPath = _storagePathFromPublicUrl(imageUrl);
        if (objectPath != null) {
          await Supabase.instance.client.storage
              .from(storageBucket)
              .remove([objectPath]);
        }
      }
    } catch (_) {}
  }

  /// Shows / hides a banner. Only the row's `active` flag changes — the
  /// banner is never deleted when merely toggled off.
  static Future<void> toggleBannerActive(int id, bool active) async {
    final updated = await Supabase.instance.client
        .from('banners')
        .update({'active': active})
        .eq('id', id)
        .select('id');
    if (updated.isEmpty) {
      throw StateError('No banner updated (RLS or missing row)');
    }
    _invalidateBannerCache();
  }

  /// Persists the admin-defined display order.
  static Future<void> updateBannerOrder(int id, int newOrder) async {
    final updated = await Supabase.instance.client
        .from('banners')
        .update({'sort_order': newOrder})
        .eq('id', id)
        .select('id');
    if (updated.isEmpty) {
      throw StateError('No banner updated (RLS or missing row)');
    }
    _invalidateBannerCache();
  }

  /// Extracts the storage object path from a public storage URL, e.g.
  /// `.../storage/v1/object/public/listings/banners/<hash>.jpg?width=...`
  /// -> `banners/<hash>.jpg`.
  static String? _storagePathFromPublicUrl(String url) {
    final marker = '/object/public/$storageBucket/';
    final idx = url.indexOf(marker);
    if (idx < 0) return null;
    var path = url.substring(idx + marker.length);
    path = path.split('?').first.trim();
    return path.isEmpty ? null : path;
  }
}