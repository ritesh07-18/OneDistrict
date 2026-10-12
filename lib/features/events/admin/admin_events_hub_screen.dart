import 'package:flutter/material.dart';
import 'package:onedistrict/core/theme/app_colors.dart';
import 'package:onedistrict/features/events/services/event_service.dart';
import 'package:onedistrict/features/events/admin/admin_bookings_screen.dart';
import 'package:onedistrict/features/events/admin/admin_events_list_screen.dart';
import 'package:onedistrict/features/events/admin/admin_qr_scanner_screen.dart';
import 'package:onedistrict/features/events/admin/admin_reports_screen.dart';
import 'package:onedistrict/features/events/admin/admin_tickets_screen.dart';

/// Admin hub for the Events & Tickets engine. All data-driven — every count
/// here comes from the RPCs, never hardcoded.
class AdminEventsHubScreen extends StatefulWidget {
  const AdminEventsHubScreen({super.key});

  @override
  State<AdminEventsHubScreen> createState() => _AdminEventsHubScreenState();
}

class _AdminEventsHubScreenState extends State<AdminEventsHubScreen> {
  Map<String, dynamic> _stats = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final s = await EventService.dashboardStats();
if (mounted) {
        setState(() {
          _stats = s;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Events & Tickets')),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_stats.isNotEmpty) ...[
              Row(
                children: [
                  Expanded(child: _statCard('${_stats['events'] ?? 0}', 'Events', Icons.event, AppColors.primary)),
                  const SizedBox(width: 8),
                  Expanded(child: _statCard('${_stats['bookings'] ?? 0}', 'Bookings', Icons.receipt_long, AppColors.purple)),
                  const SizedBox(width: 8),
                  Expanded(child: _statCard(_inr(_stats['revenue']), 'Verified ₹', Icons.account_balance_wallet, AppColors.success)),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(child: _statCard('${_stats['pending_bookings'] ?? 0}', 'Pending', Icons.hourglass_top, AppColors.statusPending(context))),
                  const SizedBox(width: 8),
                  Expanded(child: _statCard('${_stats['tickets_used'] ?? 0}', 'Entered', Icons.door_front_door, AppColors.info)),
                  const SizedBox(width: 8),
                  Expanded(child: _statCard('${_stats['tickets_sold'] ?? 0}', 'Sold', Icons.confirmation_number, AppColors.teal)),
                ],
              ),
              const SizedBox(height: 24),
            ],
            _tile(context, 'Manage Events', 'Create, edit, publish & arrange ticket types', Icons.event, AppColors.primary,
                () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminEventsListScreen()))),
            const SizedBox(height: 12),
            _tile(context, 'All Bookings', 'Verify payments, confirm & cancel bookings', Icons.receipt_long, AppColors.purple,
                () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminBookingsScreen()))),
            const SizedBox(height: 12),
            _tile(context, 'All Tickets', 'Browse issued tickets & entry status', Icons.confirmation_number, AppColors.teal,
                () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminTicketsScreen()))),
            const SizedBox(height: 12),
            _tile(context, 'QR Scanner', 'Scan tickets at the venue entry', Icons.qr_code_scanner, AppColors.warning,
                () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminQrScannerScreen()))),
            const SizedBox(height: 12),
            _tile(context, 'Reports', 'Event-wise revenue & ticket reports', Icons.bar_chart, AppColors.info,
                () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminReportsScreen()))),
          ],
        ),
      ),
    );
  }

  String _inr(dynamic v) {
    final n = (v as num?)?.toDouble() ?? 0;
    if (n >= 100000) return '${(n / 100000).toStringAsFixed(1)}L';
    if (n >= 1000) return '${(n / 1000).toStringAsFixed(1)}k';
    return n.round().toString();
  }

  Widget _statCard(String value, String label, IconData icon, Color color) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
        child: Column(
          children: [
            Icon(icon, color: color, size: 24),
            const SizedBox(height: 4),
            Text(value,
                maxLines: 1,
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: color)),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tile(BuildContext context, String title, String subtitle, IconData icon, Color color, VoidCallback onTap) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: ListTile(
        leading: CircleAvatar(backgroundColor: Colors.transparent, child: Icon(icon, color: color)),
        title: Text(title, style: TextStyle(fontWeight: FontWeight.bold, color: scheme.onSurface)),
        subtitle: Text(subtitle, style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
        trailing: Icon(Icons.arrow_forward_ios, size: 16, color: scheme.onSurfaceVariant),
        onTap: onTap,
      ),
    );
  }
}