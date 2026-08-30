import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../language_provider.dart';
import '../../core/services/analytics_service.dart';
import '../../core/services/contact_event_service.dart';
import 'sections/admin_listings_screen.dart';
import 'sections/banner_manager_screen.dart';
import 'sections/notification_center_screen.dart';
import 'sections/reviews_admin_screen.dart';
import 'sections/suggestions_admin_screen.dart';
import 'sections/reset_password_admin_screen.dart';
import 'sections/analytics_screen.dart';
import 'sections/home_sections_admin_screen.dart';
import 'sections/contact_analytics_screen.dart';
import 'sections/image_recompress_screen.dart';

class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key});

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  Map<String, dynamic>? stats;
  Map<String, int> contactTotals = {'total_calls': 0, 'total_whatsapps': 0};
  bool loading = true;

  @override
  void initState() {
    super.initState();
    loadStats();
  }

  Future<void> loadStats() async {
    try {
      final s = await AnalyticsService.getStats();
      if (mounted) stats = s;
    } catch (_) {}
    try {
      final c = await ContactEventService.getTotals();
      if (mounted) contactTotals = c;
    } catch (_) {}
    if (mounted) setState(() { loading = false; });
  }

  @override
  Widget build(BuildContext context) {
    final tr = Provider.of<LanguageProvider>(context).tr;
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Text(tr('admin_panel')),
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: loadStats,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (stats != null)
                    Row(
                      children: [
                        Expanded(child: _statCard('${stats!['total_listings']}', tr('total_listings'), Icons.list, Colors.blue)),
                        const SizedBox(width: 8),
                        Expanded(child: _statCard('${stats!['pending_listings']}', tr('pending_approval'), Icons.hourglass_empty, Colors.orange)),
                        const SizedBox(width: 8),
                        Expanded(child: _statCard('${stats!['approved_listings']}', tr('approved_listings'), Icons.check_circle, Color(0xFF16A34A))),
                      ],
                    ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(child: _statCard('${contactTotals['total_calls']}', tr('total_calls'), Icons.call, Color(0xFF16A34A))),
                      const SizedBox(width: 8),
                      Expanded(child: _statCard('${contactTotals['total_whatsapps']}', tr('total_whatsapp_msgs'), Icons.chat, const Color(0xFF25D366))),
                    ],
                  ),
                  const SizedBox(height: 24),
                  _sectionCard(
                    tr('listing_management'),
                    Icons.list_alt,
                    Colors.blue,
                    tr('listing_management_sub'),
                    () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminListingsScreen())),
                  ),
                  const SizedBox(height: 12),
                  _sectionCard(
                    tr('banner_manager'),
                    Icons.view_carousel,
                    Colors.orange,
                    tr('banner_manager_sub'),
                    () => Navigator.push(context, MaterialPageRoute(builder: (_) => const BannerManagerScreen())),
                  ),
                  const SizedBox(height: 12),
                  _sectionCard(
                    tr('push_notifications'),
                    Icons.notifications_active,
                    Colors.red,
                    tr('push_notifications_sub'),
                    () => Navigator.push(context, MaterialPageRoute(builder: (_) => const NotificationCenterScreen())),
                  ),
                  const SizedBox(height: 12),
                  _sectionCard(
                    tr('reviews_ratings'),
                    Icons.star_half,
                    Colors.amber,
                    tr('reviews_ratings_sub'),
                    () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ReviewsAdminScreen())),
                  ),
                  const SizedBox(height: 12),
                  _sectionCard(
                    tr('suggestions_admin'),
                    Icons.lightbulb,
                    Colors.orange,
                    tr('suggestions_admin_sub'),
                    () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SuggestionsAdminScreen())),
                  ),
                  const SizedBox(height: 12),
                  _sectionCard(
                    tr('reset_password_admin'),
                    Icons.lock_reset,
                    Colors.indigo,
                    tr('reset_password_admin_sub'),
                    () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ResetPasswordAdminScreen())),
                  ),
                  const SizedBox(height: 12),
                  _sectionCard(
                    tr('call_whatsapp_analytics'),
                    Icons.phone_in_talk,
                    Colors.teal,
                    tr('call_whatsapp_analytics_sub'),
                    () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ContactAnalyticsScreen())),
                  ),
                  const SizedBox(height: 12),
                  _sectionCard(
                    tr('analytics'),
                    Icons.analytics,
                    Colors.purple,
                    tr('analytics_sub'),
                    () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AnalyticsScreen())),
                  ),
                  const SizedBox(height: 12),
                  _sectionCard(
                    tr('home_sections'),
                    Icons.view_week,
                    Colors.teal,
                    tr('home_sections_sub'),
                    () => Navigator.push(context, MaterialPageRoute(builder: (_) => const HomeSectionsAdminScreen())),
                  ),
                  const SizedBox(height: 12),
                  _sectionCard(
                    tr('recompress_images'),
                    Icons.compress,
                    Colors.brown,
                    tr('recompress_images_sub'),
                    () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ImageRecompressScreen())),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _statCard(String value, String label, IconData icon, Color color) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Column(
          children: [
            Icon(icon, color: color, size: 28),
            const SizedBox(height: 4),
            Text(value, style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: color)),
            Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11, color: Colors.grey)),
          ],
        ),
      ),
    );
  }

  Widget _sectionCard(String title, IconData icon, Color color, String subtitle, VoidCallback onTap) {
    return Card(
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: Colors.transparent,
          child: Icon(icon, color: color),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(subtitle, style: const TextStyle(fontSize: 12)),
        trailing: const Icon(Icons.arrow_forward_ios, size: 16),
        onTap: onTap,
      ),
    );
  }
}
