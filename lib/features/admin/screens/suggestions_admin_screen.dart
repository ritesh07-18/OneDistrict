import 'package:flutter/material.dart';
import 'package:onedistrict/core/widgets/one_district_shimmer_skeleton.dart';
import 'package:provider/provider.dart';

import 'package:onedistrict/features/suggestions/services/suggestion_service.dart';
import 'package:onedistrict/l10n/language_provider.dart';

class SuggestionsAdminScreen extends StatefulWidget {
  const SuggestionsAdminScreen({super.key});

  @override
  State<SuggestionsAdminScreen> createState() => _SuggestionsAdminScreenState();
}

class _SuggestionsAdminScreenState extends State<SuggestionsAdminScreen> {
  List<Map<String, dynamic>> suggestions = [];
  bool loading = true;

  @override
  void initState() {
    super.initState();
    loadSuggestions();
  }

  Future<void> loadSuggestions({bool silent = false}) async {
    if (!silent) setState(() => loading = true);
    try {
      final data = await SuggestionService.fetchSuggestions();
      if (mounted) setState(() { suggestions = data; loading = false; });
    } catch (_) {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> _deleteSuggestion(int id) async {
    final tr = Provider.of<LanguageProvider>(context, listen: false).tr;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('delete_suggestion')),
        content: Text(tr('delete_suggestion_confirm')),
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
    if (confirmed != true || !mounted) return;
    try {
      await SuggestionService.deleteSuggestion(id);
      if (!mounted) return;
      loadSuggestions(silent: true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(duration: const Duration(seconds: 3), content: Text(tr('suggestion_deleted'))),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(duration: const Duration(seconds: 3), content: Text(tr('error_generic'))),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final tr = Provider.of<LanguageProvider>(context).tr;
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Text(tr('suggestions_admin')),
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
      ),
      body: loading
          ? OneDistrictShimmerSkeleton.list()
          : RefreshIndicator(
              onRefresh: () => loadSuggestions(),
              child: suggestions.isEmpty
                  ? ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: [
                        const SizedBox(height: 120),
                        const Icon(Icons.lightbulb_outline, size: 60, color: Colors.grey),
                        const SizedBox(height: 12),
                        Center(
                          child: Text(
                            tr('no_suggestions_admin'),
                            style: const TextStyle(fontSize: 16, color: Colors.grey),
                          ),
                        ),
                      ],
                    )
                  : ListView.builder(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(16),
                      itemCount: suggestions.length,
                      itemBuilder: (context, index) {
                        final s = suggestions[index];
                        final votes = s['votes'] is int
                            ? (s['votes'] as int)
                            : int.tryParse('${s['votes']}') ?? 0;
                        return Card(
                          elevation: 2,
                          margin: const EdgeInsets.only(bottom: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        s['title']?.toString() ?? '',
                                        style: const TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      if ((s['description']?.toString() ?? '').isNotEmpty) ...[
                                        const SizedBox(height: 4),
                                        Text(
                                          s['description'].toString(),
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 13,
                                            color: Colors.grey[700],
                                          ),
                                        ),
                                      ],
                                      const SizedBox(height: 8),
                                      Row(
                                        children: [
                                          const Icon(
                                            Icons.person_outline,
                                            size: 14,
                                            color: Colors.grey,
                                          ),
                                          const SizedBox(width: 4),
                                          Flexible(
                                            child: Text(
                                              s['user_name']?.toString().isNotEmpty == true
                                                  ? s['user_name'].toString()
                                                  : '-',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(fontSize: 12, color: Colors.grey),
                                            ),
                                          ),
                                          const SizedBox(width: 10),
                                          const Icon(Icons.thumb_up, size: 13, color: Color(0xFF2563EB)),
                                          const SizedBox(width: 4),
                                          Text(
                                            '$votes',
                                            style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.bold,
                                              color: Color(0xFF2563EB),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  tooltip: tr('delete_suggestion'),
                                  onPressed: () => _deleteSuggestion(
                                    s['id'] is int
                                        ? s['id'] as int
                                        : int.tryParse('${s['id']}') ?? 0,
                                  ),
                                  icon: const Icon(Icons.delete_outline, color: Colors.red),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
    );
  }
}