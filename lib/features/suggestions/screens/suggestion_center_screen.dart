import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:onedistrict/features/suggestions/services/suggestion_service.dart';
import 'package:onedistrict/l10n/language_provider.dart';
import 'package:onedistrict/core/widgets/one_district_shimmer_skeleton.dart';
import 'package:onedistrict/core/widgets/responsive_content.dart';
import 'package:onedistrict/features/auth/utils/auth_gate.dart';
import 'package:onedistrict/core/utils/seo_tags.dart';
import 'package:onedistrict/core/utils/page_seo.dart';

class SuggestionCenterScreen extends StatefulWidget {
  const SuggestionCenterScreen({super.key});

  @override
  State<SuggestionCenterScreen> createState() => _SuggestionCenterScreenState();
}

class _SuggestionCenterScreenState extends State<SuggestionCenterScreen> {
  List<Map<String, dynamic>> _suggestions = [];
  Set<int> _votedIds = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    seo.set(
      title: PageSeo.suggestionsTitle,
      description: PageSeo.suggestionsDescription,
      keywords: PageSeo.suggestionsKeywords,
    );
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final results = await Future.wait([
        SuggestionService.fetchSuggestions(),
        SuggestionService.fetchVotedIds(),
      ]);
      if (!mounted) return;
      setState(() {
        _suggestions = (results[0] as List<dynamic>).cast<Map<String, dynamic>>();
        _votedIds = results[1] as Set<int>;
      });
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _toggleVote(int id) async {
    if (!await requireLogin(context)) return;
    if (!mounted) return;
    final index = _suggestions.indexWhere((s) => s['id'] == id);
    if (index < 0) return;
    final voted = _votedIds.contains(id);
    final suggestion = _suggestions[index];
    final currentVotes = suggestion['votes'] is int
        ? (suggestion['votes'] as int)
        : int.tryParse('${suggestion['votes']}') ?? 0;

    setState(() {
      suggestion['votes'] = currentVotes + (voted ? -1 : 1);
      if (voted) {
        _votedIds.remove(id);
      } else {
        _votedIds.add(id);
      }
    });

    try {
      if (voted) {
        await SuggestionService.unvote(id);
      } else {
        await SuggestionService.vote(id);
      }
    } catch (_) {
      setState(() {
        suggestion['votes'] = currentVotes;
        if (voted) {
          _votedIds.add(id);
        } else {
          _votedIds.remove(id);
        }
      });
    }
  }

  Future<void> _confirmDelete(int id) async {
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(duration: const Duration(seconds: 3), content: Text(tr('suggestion_deleted'))),
      );
      await _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(duration: const Duration(seconds: 3), content: Text(tr('error_generic'))),
        );
      }
    }
  }

  Future<void> _openAddDialog() async {
    if (!await requireLogin(context)) return;
    if (!mounted) return;
    final tr = Provider.of<LanguageProvider>(context, listen: false).tr;
    final titleController = TextEditingController();
    final descController = TextEditingController();

    final title = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.lightbulb, color: Color(0xFFFF9800)),
            const SizedBox(width: 8),
            Expanded(child: Text(tr('suggest_a_feature'))),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleController,
                autofocus: true,
                maxLength: 80,
                decoration: InputDecoration(
                  labelText: tr('suggestion_title'),
                  hintText: tr('suggestion_title_hint'),
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: descController,
                maxLines: 3,
                maxLength: 300,
                decoration: InputDecoration(
                  labelText: tr('description'),
                  hintText: tr('suggestion_desc_hint'),
                  border: const OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(tr('cancel')),
          ),
          FilledButton(
            onPressed: () {
              final t = titleController.text.trim();
              if (t.isEmpty) {
                ScaffoldMessenger.of(ctx).showSnackBar(
                  SnackBar(duration: const Duration(seconds: 3), content: Text(tr('suggestion_title_required'))),
                );
                return;
              }
              Navigator.pop(ctx, t);
            },
            child: Text(tr('submit')),
          ),
        ],
      ),
    );

    if (title == null || !mounted) return;

    try {
      await SuggestionService.addSuggestion(
        title: title,
        description: descController.text.trim(),
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(duration: const Duration(seconds: 3), content: Text(tr('suggestion_added'))),
        );
      }
      await _load();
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
        title: Text(tr('suggestion_center')),
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openAddDialog,
        backgroundColor: const Color(0xFFFF9800),
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: Text(tr('suggest_a_feature')),
      ),
      body: ResponsiveContent(
        maxWidth: 1000,
        child: Column(
        children: [
          _header(tr),
          const SizedBox(height: 4),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _load,
              child: _buildBody(tr),
            ),
          ),
        ],
      ),
      ),
    );
  }

  Widget _header(String Function(String) tr) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFFFF9800), Color(0xFFFF5722)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.emoji_events, color: Colors.white, size: 30),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr('suggestion_leaderboard'),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  tr('suggestion_center_desc'),
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.85),
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(String Function(String) tr) {
    if (_loading) {
      return OneDistrictShimmerSkeleton.list();
    }

    if (_suggestions.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          const SizedBox(height: 120),
          const Icon(Icons.lightbulb_outline, size: 60, color: Colors.grey),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 40),
            child: Text(
              tr('no_suggestions'),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 16, color: Colors.grey),
            ),
          ),
        ],
      );
    }

    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
      itemCount: _suggestions.length,
      itemBuilder: (context, index) {
        final s = _suggestions[index];
        final id = s['id'];
        final votes = s['votes'] is int
            ? (s['votes'] as int)
            : int.tryParse('${s['votes']}') ?? 0;
        final voted = _votedIds.contains(id);
        return _SuggestionCard(
          rank: index + 1,
          title: s['title']?.toString() ?? '',
          description: s['description']?.toString() ?? '',
          userName: s['user_name']?.toString() ?? '',
          createdAt: s['created_at'],
          votes: votes,
          voted: voted,
          onVote: () => _toggleVote(id),
          onDelete: SuggestionService.canDeleteSuggestion(s)
              ? () => _confirmDelete(id)
              : null,
        );
      },
    );
  }
}

class _SuggestionCard extends StatelessWidget {
  final int rank;
  final String title;
  final String description;
  final String userName;
  final dynamic createdAt;
  final int votes;
  final bool voted;
  final VoidCallback onVote;
  final VoidCallback? onDelete;

  const _SuggestionCard({
    required this.rank,
    required this.title,
    required this.description,
    required this.userName,
    required this.createdAt,
    required this.votes,
    required this.voted,
    required this.onVote,
    this.onDelete,
  });

  Color _rankColor() {
    switch (rank) {
      case 1:
        return const Color(0xFFFFA000);
      case 2:
        return const Color(0xFF90A4AE);
      case 3:
        return const Color(0xFFBF8970);
      default:
        return const Color(0xFF9E9E9E);
    }
  }

  String _formatDate(dynamic value) {
    final dt = DateTime.tryParse(value?.toString() ?? '');
    if (dt == null) return '';
    final local = dt.toLocal();
    final now = DateTime.now();
    if (local.year == now.year &&
        local.month == now.month &&
        local.day == now.day) {
      return 'Today';
    }
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return '${local.day} ${months[local.month - 1]} ${local.year}';
  }

  @override
  Widget build(BuildContext context) {
    final tr = Provider.of<LanguageProvider>(context).tr;
    return Card(
      elevation: 2,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: _rankColor(),
                shape: BoxShape.circle,
              ),
              child: Text(
                '$rank',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  if (description.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      description,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.grey[700],
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.person_outline, size: 14, color: Colors.grey),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              userName.isEmpty ? '-' : userName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12, color: Colors.grey),
                            ),
                          ),
                          if (_formatDate(createdAt).isNotEmpty) ...[
                            const Text(' • ', style: TextStyle(color: Colors.grey)),
                            Text(
                              _formatDate(createdAt),
                              style: const TextStyle(fontSize: 12, color: Colors.grey),
                            ),
                          ],
                        ],
                      ),
                      InkWell(
                        borderRadius: BorderRadius.circular(20),
                        onTap: onVote,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: voted
                                ? const Color(0xFF2563EB).withValues(alpha: 0.12)
                                : Colors.grey.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                voted ? Icons.thumb_up : Icons.thumb_up_outlined,
                                size: 16,
                                color: voted ? const Color(0xFF2563EB) : Colors.grey,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                '$votes',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                  color: voted ? const Color(0xFF2563EB) : Colors.grey[800],
                                ),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                voted ? tr('voted') : tr('vote_now'),
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: voted ? const Color(0xFF2563EB) : Colors.grey[700],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (onDelete != null)
                        InkWell(
                          borderRadius: BorderRadius.circular(20),
                          onTap: onDelete,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              color: Colors.red.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.delete_outline, size: 16, color: Colors.red),
                                const SizedBox(width: 4),
                                Text(
                                  tr('delete'),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.red,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}