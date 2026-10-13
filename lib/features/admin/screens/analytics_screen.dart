import 'package:flutter/material.dart';
import 'package:onedistrict/core/widgets/one_district_shimmer_skeleton.dart';
import 'package:provider/provider.dart';
import 'package:onedistrict/l10n/language_provider.dart';
import 'package:onedistrict/features/admin/services/analytics_service.dart';

class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({super.key});

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  Map<String, dynamic>? stats;
  Map<String, int>? categoryCounts;
  bool loading = true;

  @override
  void initState() {
    super.initState();
    loadAnalytics();
  }

  Future<void> loadAnalytics() async {
    setState(() => loading = true);
    final s = await AnalyticsService.getStats();
    final c = await AnalyticsService.getCategoryCounts();
    if (mounted) setState(() { stats = s; categoryCounts = c; loading = false; });
  }

  @override
  Widget build(BuildContext context) {
    final tr = Provider.of<LanguageProvider>(context).tr;
    final trCategory = Provider.of<LanguageProvider>(context).trCategory;
    final trWith = Provider.of<LanguageProvider>(context).trWith;
    return Scaffold(
      appBar: AppBar(
        title: Text(tr('analytics')),
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: loadAnalytics,
          ),
        ],
      ),
      body: loading
          ? OneDistrictShimmerSkeleton.list()
          : RefreshIndicator(
              onRefresh: loadAnalytics,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  _buildStatCard(tr('daily_active_users'), '${stats?['daily_active_users'] ?? 0}', Icons.people, Colors.blue),
                  const SizedBox(height: 12),
                  _buildStatCard(tr('new_users_7d'), '${stats?['new_users_last_week'] ?? 0}', Icons.person_add, Color(0xFF16A34A)),
                  const SizedBox(height: 12),
                  _buildStatCard(tr('total_users'), '${stats?['total_users'] ?? 0}', Icons.group, Colors.purple),
                  const SizedBox(height: 24),
                  Text(tr('listings_overview'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(child: _buildMiniStat(tr('total'), '${stats?['total_listings'] ?? 0}', Colors.blue)),
                      const SizedBox(width: 8),
                      Expanded(child: _buildMiniStat(tr('approved'), '${stats?['approved_listings'] ?? 0}', Color(0xFF16A34A))),
                      const SizedBox(width: 8),
                      Expanded(child: _buildMiniStat(tr('pending'), '${stats?['pending_listings'] ?? 0}', Colors.orange)),
                    ],
                  ),
                  const SizedBox(height: 24),
                  Text(tr('by_category'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 12),
                  ...['property', 'business', 'vehicle', 'service'].map((cat) {
                    final total = categoryCounts?['${cat}_total'] ?? 0;
                    final pending = categoryCounts?['${cat}_pending'] ?? 0;
                    return Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: _colorFor(cat).withValues(alpha: 0.2),
                          child: Icon(_iconFor(cat), color: _colorFor(cat)),
                        ),
                        title: Text(trCategory(cat[0].toUpperCase() + cat.substring(1))),
                        subtitle: Text(trWith('total_pending', {'total': '$total', 'pending': '$pending'})),
                        trailing: total > 0
                            ? Text(trWith('approved_pct', {'pct': '${((total - pending) * 100 ~/ total)}'}),
                                style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF16A34A)))
                            : null,
                      ),
                    );
                  }),
                ],
              ),
            ),
    );
  }

  Widget _buildStatCard(String title, String value, IconData icon, Color color) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            CircleAvatar(
              radius: 24,
              backgroundColor: color.withValues(alpha: 0.15),
              child: Icon(icon, color: color, size: 28),
            ),
            const SizedBox(width: 16),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(color: Colors.grey)),
                Text(value, style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: color)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMiniStat(String label, String value, Color color) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Column(
          children: [
            Text(value, style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: color)),
            Text(label, style: const TextStyle(color: Colors.grey)),
          ],
        ),
      ),
    );
  }

  Color _colorFor(String cat) {
    switch (cat) {
      case 'property': return Color(0xFF16A34A);
      case 'business': return Colors.purple;
      case 'vehicle': return Colors.blue;
      case 'service': return Colors.orange;
      default: return Colors.grey;
    }
  }

  IconData _iconFor(String cat) {
    switch (cat) {
      case 'property': return Icons.home_work;
      case 'business': return Icons.business;
      case 'vehicle': return Icons.directions_car;
      case 'service': return Icons.handyman;
      default: return Icons.category;
    }
  }
}
