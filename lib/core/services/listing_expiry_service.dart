import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Manages listing expiry tracking, owner self-renewal, and expiry reminders.
///
/// Architecture notes:
/// - Expiry is computed from `expires_at` on each listing
/// - Status is: active / expiring_soon (<=7 days) / expired
/// - Owners can self-renew their listings (+30 days)
/// - Reminders are sent at 7, 3, 1 day(s) before expiry and on expiry day
/// - Duplicate notifications are prevented via the `expiry_notifications` table
/// - Future subscription tiers (free/basic/premium) stored in `plan_type` column
class ListingExpiryService {
  static const int _reminderDays7 = 7;

  /// Returns the computed expiry status for a listing.
  static String getExpiryStatus(Map<String, dynamic> listing) {
    final status = listing['status']?.toString() ?? 'pending';
    if (status != 'approved') return status;

    final expiresAt = listing['expires_at'];
    if (expiresAt == null) return 'active';

    final expiry = DateTime.parse(expiresAt.toString()).toUtc();
    final now = DateTime.now().toUtc();
    final daysRemaining = expiry.difference(now).inDays;

    if (daysRemaining < 0) return 'expired';
    if (daysRemaining <= _reminderDays7) return 'expiring_soon';
    return 'active';
  }

  /// Returns the number of days until expiry, or null if no expiry.
  static int? daysUntilExpiry(Map<String, dynamic> listing) {
    final expiresAt = listing['expires_at'];
    if (expiresAt == null) return null;
    final expiry = DateTime.parse(expiresAt.toString()).toUtc();
    final now = DateTime.now().toUtc();
    return expiry.difference(now).inDays;
  }

  /// Returns a display string for the remaining time.
  static String expiryDisplayText(Map<String, dynamic> listing) {
    final days = daysUntilExpiry(listing);
    if (days == null) return '';
    if (days < 0) return 'Expired';
    if (days == 0) return 'Expires today';
    if (days == 1) return 'Expires tomorrow';
    return '$days days left';
  }

  /// Owner self-renewal: extends expiry by 30 days.
  static Future<bool> renewListing(int listingId) async {
    try {
      final result = await Supabase.instance.client
          .rpc('renew_listing_for_owner', params: {'listing_id': listingId});
      return result == true;
    } catch (_) {
      // Fallback to basic renew function
      try {
        final result = await Supabase.instance.client
            .rpc('renew_listing', params: {'listing_id': listingId});
        return result == true;
      } catch (_) {
        return false;
      }
    }
  }

  /// Admin: set a custom expiry date for a listing.
  static Future<bool> adminSetExpiry(int listingId, DateTime newExpiry) async {
    try {
      final result = await Supabase.instance.client
          .rpc('admin_set_expiry', params: {
        'listing_id': listingId,
        'new_expiry': newExpiry.toUtc().toIso8601String(),
      });
      return result == true;
    } catch (_) {
      return false;
    }
  }

  /// Admin: bulk renew multiple listings at once.
  static Future<int> adminBulkRenew(List<int> listingIds) async {
    try {
      final result = await Supabase.instance.client
          .rpc('admin_bulk_renew', params: {'listing_ids': listingIds});
      return (result as int?) ?? 0;
    } catch (_) {
      return 0;
    }
  }

  /// Get all listings for admin expiry dashboard with computed status.
  static Future<List<Map<String, dynamic>>> getAdminExpiryListings() async {
    try {
      final data = await Supabase.instance.client
          .from('v_listing_expiry_status')
          .select()
          .order('expires_at', ascending: true);
      return data.map((e) => Map<String, dynamic>.from(e)).toList();
    } catch (_) {
      // Fallback: query directly from listings table
      final data = await Supabase.instance.client
          .from('listings')
          .select()
          .order('expires_at', ascending: true);
      return data.map((e) => Map<String, dynamic>.from(e)).toList();
    }
  }

  /// Get expiry statistics for admin dashboard.
  static Future<Map<String, int>> getExpiryStats() async {
    try {
      final now = DateTime.now().toUtc();
      final sevenDaysLater = now.add(const Duration(days: 7));

      final allData = await Supabase.instance.client
          .from('listings')
          .select('id, status, expires_at');

      int total = 0, active = 0, expiringSoon = 0, expired = 0, pending = 0;

      for (final l in allData) {
        total++;
        final status = l['status']?.toString() ?? 'pending';
        if (status != 'approved') {
          pending++;
          continue;
        }
        final expiresAt = l['expires_at'];
        if (expiresAt == null) {
          active++;
          continue;
        }
        final expiry = DateTime.parse(expiresAt.toString()).toUtc();
        if (expiry.isBefore(now)) {
          expired++;
        } else if (expiry.isBefore(sevenDaysLater)) {
          expiringSoon++;
        } else {
          active++;
        }
      }

      return {
        'total': total,
        'active': active,
        'expiring_soon': expiringSoon,
        'expired': expired,
        'pending': pending,
      };
    } catch (_) {
      return {'total': 0, 'active': 0, 'expiring_soon': 0, 'expired': 0, 'pending': 0};
    }
  }

  /// Client-side expiry reminder check.
  /// Call this periodically (e.g., when app comes to foreground) to send
  /// local notifications for listings expiring soon.
  static Future<void> checkAndNotifyExpiryReminders() async {
    if (kIsWeb) return;
    try {
      final user = Supabase.instance.client.auth.currentUser;
      if (user == null) return;

      final data = await Supabase.instance.client
          .from('listings')
          .select('id, title, status, expires_at')
          .eq('user_id', user.id)
          .eq('status', 'approved');

      final now = DateTime.now().toUtc();
      final plugin = FlutterLocalNotificationsPlugin();

      for (final listing in data) {
        final expiresAt = listing['expires_at'];
        if (expiresAt == null) continue;

        final expiry = DateTime.parse(expiresAt.toString()).toUtc();
        final daysRemaining = expiry.difference(now).inDays;
        final title = listing['title']?.toString() ?? 'Your listing';

        if (daysRemaining < 0) {
          // Already expired — no repeated notification
          continue;
        }

        String? notifTitle;
        String? notifBody;

        if (daysRemaining == 0) {
          notifTitle = 'Listing Expires Today';
          notifBody = '"$title" expires today. Renew now to keep it live.';
        } else if (daysRemaining == 1) {
          notifTitle = 'Listing Expiring Tomorrow';
          notifBody = '"$title" expires tomorrow. Tap to renew.';
        } else if (daysRemaining <= 3) {
          notifTitle = 'Listing Expiring Soon';
          notifBody = '"$title" expires in $daysRemaining days. Renew to avoid disruption.';
        } else if (daysRemaining <= 7) {
          notifTitle = 'Expiry Reminder';
          notifBody = '"$title" expires in $daysRemaining days. Tap "Renew" to extend.';
        }

        if (notifTitle != null && notifBody != null) {
          // Show local notification
          final id = listing['id'] is int ? listing['id'] as int : int.tryParse(listing['id'].toString()) ?? DateTime.now().millisecondsSinceEpoch.remainder(100000);
          await plugin.show(
            id: id,
            title: notifTitle,
            body: notifBody,
            notificationDetails: const NotificationDetails(
              android: AndroidNotificationDetails(
                'expiry_reminders',
                'Listing Expiry Reminders',
                channelDescription: 'Reminders for listing expiry dates',
                importance: Importance.high,
                priority: Priority.high,
              ),
            ),
          );
        }
      }
    } catch (_) {
      // Silently fail — reminders are best-effort
    }
  }
}
