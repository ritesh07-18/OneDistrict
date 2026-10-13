import 'package:flutter/material.dart';
import 'package:onedistrict/core/widgets/one_district_shimmer_skeleton.dart';
import 'package:provider/provider.dart';
import 'package:onedistrict/l10n/language_provider.dart';
import 'package:onedistrict/features/listings/services/contact_event_service.dart';

class ContactAnalyticsScreen extends StatefulWidget {
  const ContactAnalyticsScreen({super.key});

  @override
  State<ContactAnalyticsScreen> createState() => _ContactAnalyticsScreenState();
}

class _ContactAnalyticsScreenState extends State<ContactAnalyticsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  List<Map<String, dynamic>> allStats = [];
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    loadStats();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> loadStats({bool silent = false}) async {
    if (!silent) setState(() => loading = true);
    final data = await ContactEventService.getContactStats();
    if (mounted) setState(() { allStats = data; loading = false; });
  }

  List<Map<String, dynamic>> _filtered(String? eventType) {
    if (eventType == null) return allStats;
    return allStats.where((s) {
      final val = s[eventType];
      return val != null && (val is int ? val : 0) > 0;
    }).toList()
      ..sort((a, b) {
        final aVal = a[eventType] ?? 0;
        final bVal = b[eventType] ?? 0;
        return (bVal as int).compareTo(aVal as int);
      });
  }

  @override
  Widget build(BuildContext context) {
    final tr = Provider.of<LanguageProvider>(context).tr;
    return Scaffold(
      appBar: AppBar(
        title: Text(tr('call_whatsapp_analytics')),
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: Colors.white,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          tabs: [
            Tab(text: tr('all')),
            Tab(text: tr('calls')),
            Tab(text: tr('whatsapp_clicks')),
          ],
        ),
      ),
      body: loading
          ? OneDistrictShimmerSkeleton.list()
          : allStats.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.phone_in_talk, size: 60, color: Colors.grey),
                      const SizedBox(height: 12),
                      Text(tr('no_events_yet'), style: const TextStyle(fontSize: 16)),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: () => loadStats(silent: true),
                  child: TabBarView(
                    controller: _tabController,
                    children: [
                      _buildList(_filtered(null), tr, null),
                      _buildList(_filtered('call'), tr, 'call'),
                      _buildList(_filtered('whatsapp'), tr, 'whatsapp'),
                    ],
                  ),
                ),
    );
  }

  Widget _buildList(List<Map<String, dynamic>> items, String Function(String) tr, String? eventType) {
    if (items.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.phone_in_talk, size: 60, color: Colors.grey),
            const SizedBox(height: 12),
            Text(tr('no_events_yet'), style: const TextStyle(fontSize: 16)),
          ],
        ),
      );
    }

    final totalAll = items.fold<int>(0, (sum, s) => sum + ((s['total'] ?? 0) as int));
    final totalCalls = items.fold<int>(0, (sum, s) => sum + ((s['calls'] ?? 0) as int));
    final totalWhatsapps = items.fold<int>(0, (sum, s) => sum + ((s['whatsapps'] ?? 0) as int));

    return Column(
      children: [
        Container(
          margin: const EdgeInsets.fromLTRB(12, 12, 12, 4),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            children: [
              _summaryItem('$totalAll', tr('all'), const Color(0xFF2563EB)),
              const SizedBox(width: 16),
              _summaryItem('$totalCalls', tr('calls'), const Color(0xFF16A34A)),
              const SizedBox(width: 16),
              _summaryItem('$totalWhatsapps', tr('whatsapp_clicks'), const Color(0xFF25D366)),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: items.length,
            itemBuilder: (context, index) {
              final item = items[index];
              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              item['listing_title']?.toString().isNotEmpty == true
                                  ? item['listing_title']
                                  : 'Unknown',
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: const Color(0xFF2563EB).withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              '${item['total']}',
                              style: const TextStyle(
                                color: Color(0xFF2563EB),
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (item['listing_type']?.toString().isNotEmpty == true) ...[
                        const SizedBox(height: 4),
                        Text(
                          item['listing_type'],
                          style: const TextStyle(color: Colors.grey, fontSize: 12),
                        ),
                      ],
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          _countChip(
                            Icons.call,
                            '${item['calls']}',
                            const Color(0xFF16A34A),
                          ),
                          const SizedBox(width: 10),
                          _countChip(
                            Icons.chat,
                            '${item['whatsapps']}',
                            const Color(0xFF25D366),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _summaryItem(String value, String label, Color color) {
    return Expanded(
      child: Column(
        children: [
          Text(value, style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: color)),
          const SizedBox(height: 2),
          Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11, color: Colors.grey)),
        ],
      ),
    );
  }

  Widget _countChip(IconData icon, String count, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 5),
          Text(count, style: TextStyle(fontWeight: FontWeight.bold, color: color, fontSize: 13)),
        ],
      ),
    );
  }
}
