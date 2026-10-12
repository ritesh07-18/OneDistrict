import 'package:supabase_flutter/supabase_flutter.dart';

class ContactEventService {
  static Future<void> logEvent({
    required String listingId,
    required String listingTitle,
    required String listingType,
    required String eventType,
  }) async {
    try {
      final numericId = int.tryParse(listingId);
      if (numericId == null) return;
      await Supabase.instance.client.from('contact_events').insert({
        'listing_id': numericId,
        'listing_title': listingTitle,
        'listing_type': listingType,
        'event_type': eventType,
      });
    } catch (e) {
      // Silently fail – tracking should never block the user
    }
  }

  static Future<Map<String, int>> getTotals() async {
    int totalCalls = 0;
    int totalWhatsapps = 0;
    try {
      final calls = await Supabase.instance.client
          .from('contact_events')
          .select('id')
          .eq('event_type', 'call');
      totalCalls = calls.length;
    } catch (_) {}
    try {
      final whatsapps = await Supabase.instance.client
          .from('contact_events')
          .select('id')
          .eq('event_type', 'whatsapp');
      totalWhatsapps = whatsapps.length;
    } catch (_) {}
    return {'total_calls': totalCalls, 'total_whatsapps': totalWhatsapps};
  }

  static Future<List<Map<String, dynamic>>> getContactStats() async {
    try {
      final data = await Supabase.instance.client
          .from('contact_events')
          .select('listing_id, listing_title, listing_type, event_type');

      final map = <String, Map<String, dynamic>>{};
      for (final row in data) {
        final lid = row['listing_id']?.toString() ?? '';
        if (lid.isEmpty) continue;
        map.putIfAbsent(lid, () => {
          'listing_id': lid,
          'listing_title': row['listing_title'] ?? '',
          'listing_type': row['listing_type'] ?? '',
          'calls': 0,
          'whatsapps': 0,
          'total': 0,
        });
        final entry = map[lid]!;
        if (row['event_type'] == 'call') {
          entry['calls'] = ((entry['calls'] ?? 0) as int) + 1;
        } else if (row['event_type'] == 'whatsapp') {
          entry['whatsapps'] = ((entry['whatsapps'] ?? 0) as int) + 1;
        }
        entry['total'] = ((entry['total'] ?? 0) as int) + 1;
      }

      final list = map.values.toList();
      list.sort((a, b) => ((b['total'] ?? 0) as int).compareTo((a['total'] ?? 0) as int));
      return list;
    } catch (_) {
      return [];
    }
  }
}
