import 'package:supabase_flutter/supabase_flutter.dart';

class AnalyticsService {
  static Future<Map<String, dynamic>> getStats() async {
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);

    final allListings = await Supabase.instance.client
        .from('listings')
        .select('id, status');

    final totalListings = allListings.length;
    final pendingListings = allListings.where((l) => l['status'] == 'pending').length;
    final approvedListings = allListings.where((l) => l['status'] == 'approved').length;

    int allUsers = 0;
    int newUsers = 0;
    try {
      final result = await Supabase.instance.client.rpc('get_user_stats');
      allUsers = result['total'] ?? 0;
      newUsers = result['new_last_week'] ?? 0;
    } catch (_) {
      try {
        final profiles = await Supabase.instance.client
            .from('user_profiles')
            .select('created_at');
        allUsers = profiles.length;
        newUsers = profiles.where((p) {
          final date = DateTime.tryParse(p['created_at']?.toString() ?? '');
          return date != null && date.isAfter(todayStart.subtract(const Duration(days: 7)));
        }).length;
      } catch (_) {}
    }

    int dauCount = 0;
    try {
      final dauSessions = await Supabase.instance.client
          .from('user_sessions')
          .select('user_id')
          .gte('session_start', todayStart.toIso8601String());
      final uniqueUsers = <String>{};
      for (final s in dauSessions) {
        if (s['user_id'] != null) uniqueUsers.add(s['user_id'].toString());
      }
      dauCount = uniqueUsers.length;
    } catch (_) {}

    return {
      'total_listings': totalListings,
      'pending_listings': pendingListings,
      'approved_listings': approvedListings,
      'total_users': allUsers,
      'new_users_last_week': newUsers,
      'daily_active_users': dauCount,
    };
  }

  static Future<Map<String, int>> getCategoryCounts() async {
    final types = ['Property', 'Business', 'Vehicle', 'Service'];
    final result = <String, int>{};

    for (final type in types) {
      final listings = await Supabase.instance.client
          .from('listings')
          .select('status')
          .eq('type', type);

      result['${type.toLowerCase()}_total'] = listings.length;
      result['${type.toLowerCase()}_pending'] = listings.where((l) => l['status'] == 'pending').length;
    }

    return result;
  }
}
