import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:onedistrict/core/constants/app_constants.dart';

class SuggestionService {
  /// Leaderboard: suggestions with the most votes on top.
  static Future<List<Map<String, dynamic>>> fetchSuggestions() async {
    final data = await Supabase.instance.client
        .from('v_suggestions')
        .select()
        .order('votes', ascending: false)
        .order('created_at', ascending: false)
        .limit(200);
    return data.cast<Map<String, dynamic>>();
  }

  /// The single top suggestion, used for the home page preview card.
  static Future<Map<String, dynamic>?> getTopSuggestion() async {
    try {
      final data = await Supabase.instance.client
          .from('v_suggestions')
          .select('title, votes')
          .order('votes', ascending: false)
          .order('created_at', ascending: false)
          .limit(1);
      if (data.isEmpty) return null;
      return Map<String, dynamic>.from(data.first);
    } catch (_) {
      return null;
    }
  }

  static Future<Map<String, dynamic>> addSuggestion({
    required String title,
    String description = '',
  }) async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) throw Exception('Not logged in');

    final name = await _fetchName(user);
    final row = await Supabase.instance.client
        .from('suggestions')
        .insert({
          'title': title,
          'description': description,
          'user_id': user.id,
          'user_name': name,
        })
        .select()
        .single();
    return Map<String, dynamic>.from(row);
  }

  static Future<void> vote(int suggestionId) async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return;
    await Supabase.instance.client.from('suggestion_votes').insert({
      'suggestion_id': suggestionId,
      'user_id': user.id,
    });
  }

  static Future<void> unvote(int suggestionId) async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return;
    await Supabase.instance.client
        .from('suggestion_votes')
        .delete()
        .match({'suggestion_id': suggestionId, 'user_id': user.id});
  }

  static Future<void> deleteSuggestion(int suggestionId) async {
    await Supabase.instance.client
        .from('suggestions')
        .delete()
        .eq('id', suggestionId);
  }

  /// True when the current user may delete the suggestion (the author or admin).
  /// Matches the app's admin check: is_admin metadata OR the admin email.
  static bool canDeleteSuggestion(dynamic suggestion) {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return false;
    if (isAdminUser(user)) return true;
    return suggestion?['user_id']?.toString() == user.id;
  }

  static bool isAdminUser(User? user) {
    return user != null &&
        (user.userMetadata?['is_admin'] == true ||
            user.email == kAdminEmail);
  }

  /// Ids of the suggestions the current user has already voted on.
  static Future<Set<int>> fetchVotedIds() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return {};
    final data = await Supabase.instance.client
        .from('suggestion_votes')
        .select('suggestion_id')
        .eq('user_id', user.id);
    final ids = <int>{};
    for (final row in data) {
      final id = row['suggestion_id'];
      if (id is int) {
        ids.add(id);
      } else if (id is num) {
        ids.add(id.toInt());
      }
    }
    return ids;
  }

  static Future<String> _fetchName(User user) async {
    try {
      final profile = await Supabase.instance.client
          .from('profiles')
          .select('name')
          .eq('id', user.id)
          .maybeSingle();
      final name = profile?['name']?.toString().trim() ?? '';
      if (name.isNotEmpty) return name;
    } catch (_) {}
    return (user.email ?? '').split('@').first;
  }
}