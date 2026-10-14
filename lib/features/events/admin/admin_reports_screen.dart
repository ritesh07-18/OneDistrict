import 'package:flutter/material.dart';
import 'package:onedistrict/core/widgets/one_district_shimmer_skeleton.dart';
import 'package:onedistrict/core/widgets/one_district_three_dot_loader.dart';
import 'package:onedistrict/core/theme/app_colors.dart';
import 'package:onedistrict/features/events/models/event_models.dart';
import 'package:onedistrict/features/events/services/event_service.dart';

/// Admin: event-wise revenue & ticket reports. Figures come from the RPCs.
class AdminReportsScreen extends StatefulWidget {
  const AdminReportsScreen({super.key});

  @override
  State<AdminReportsScreen> createState() => _AdminReportsScreenState();
}

class _AdminReportsScreenState extends State<AdminReportsScreen> {
  List<Event> _events = [];
  String _selectedEventId = '';
  bool _loadingEvents = true;
  bool _loadingReport = false;
  Map<String, dynamic> _report = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final events = await EventService.fetchAllEvents();
      if (mounted) {
        setState(() {
          _events = events;
          _loadingEvents = false;
        });
      }
      await _loadReport();
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingEvents = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(duration: Duration(seconds: 3), content: Text('Could not load events.')),
      );
    }
  }

  Future<void> _loadReport() async {
    setState(() => _loadingReport = true);
    try {
      final r = await EventService.reports(
        eventId: _selectedEventId.isEmpty ? null : _selectedEventId,
      );
      if (!mounted) return;
      setState(() {
        _report = r;
        _loadingReport = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingReport = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Reports')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Event', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: scheme.onSurfaceVariant)),
          const SizedBox(height: 6),
          _loadingEvents
              ? const OneDistrictThreeDotLoader()
              : DropdownButtonFormField<String>(
                  initialValue: _selectedEventId,
                  decoration: const InputDecoration(prefixIcon: Icon(Icons.event)),
                  items: [
                    const DropdownMenuItem(value: '', child: Text('All events')),
                    for (final e in _events)
                      DropdownMenuItem(value: e.id, child: Text(e.name, overflow: TextOverflow.ellipsis)),
                  ],
                  onChanged: (v) {
                    setState(() => _selectedEventId = v ?? '');
                    _loadReport();
                  },
                ),
          const SizedBox(height: 16),
          if (_loadingReport)
            OneDistrictShimmerSkeleton.list(count: 3)
          else if (_report.isNotEmpty) ...[
            _overviewRow(context),
            const SizedBox(height: 8),
            _eventBreakdownCard(scheme),
            _ticketTypeCard(scheme),
          ],
        ],
      ),
    );
  }

  Map<String, dynamic> _overview() {
    final o = _report['overview'];
    return o is Map<String, dynamic> ? o : {};
  }

  Widget _overviewRow(BuildContext context) {
    final o = _overview();
    return Column(
      children: [
        Row(
          children: [
            Expanded(child: _stat('Events', '${o['events'] ?? 0}', Icons.event, AppColors.primary)),
            const SizedBox(width: 8),
            Expanded(child: _stat('Tickets sold', '${o['tickets_sold'] ?? 0}', Icons.confirmation_number, AppColors.teal)),
            const SizedBox(width: 8),
            Expanded(child: _stat('Entered', '${o['tickets_used'] ?? 0}', Icons.door_front_door, AppColors.info)),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(child: _stat('Revenue', _inr(o['revenue']), Icons.account_balance_wallet, AppColors.success)),
            const SizedBox(width: 8),
            Expanded(child: _stat('Remaining', '${o['tickets_remaining'] ?? 0}', Icons.event_available, AppColors.statusPending(context))),
            const SizedBox(width: 8),
            Expanded(child: _stat('Cancelled', '${o['cancelled_tickets'] ?? 0}', Icons.event_busy, AppColors.danger)),
          ],
        ),
      ],
    );
  }

  Widget _eventBreakdownCard(ColorScheme scheme) {
    final items = _report['per_event'];
    if (items is! List || items.isEmpty) return const SizedBox.shrink();
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 8),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Events breakdown', style: TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            for (final it in items)
              if (it is Map<String, dynamic>)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              it['event_name']?.toString() ?? 'Event',
                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                            ),
                            Text(
                              '${it['bookings'] ?? 0} bookings · ${it['tickets'] ?? 0} tickets',
                              style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
                            ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(_inr(it['revenue']), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: AppColors.success)),
                          Text('${it['used'] ?? 0} entered · ${it['remaining'] ?? 0} left',
                              style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant)),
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

  Widget _ticketTypeCard(ColorScheme scheme) {
    final items = _report['per_ticket_type'];
    if (items is! List || items.isEmpty) return const SizedBox.shrink();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Tickets by type', style: TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            for (final it in items)
              if (it is Map<String, dynamic>)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              it['name']?.toString() ?? 'Ticket',
                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                            ),
                            Text(
                              '${it['event_name'] ?? ''}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
                            ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            '${it['sold_quantity'] ?? 0}/${it['total_quantity'] ?? 0}',
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                          ),
                          Text(formatINR((it['revenue'] as num?)?.toDouble() ?? 0),
                              style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant)),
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

  String _inr(dynamic v) {
    final n = (v as num?)?.toDouble() ?? 0;
    if (n >= 100000) return '₹${(n / 100000).toStringAsFixed(1)}L';
    if (n >= 1000) return '₹${(n / 1000).toStringAsFixed(1)}k';
    return formatINR(n);
  }

  Widget _stat(String label, String value, IconData icon, Color color) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
        child: Column(
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(height: 4),
            Text(value, maxLines: 1, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: color)),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}