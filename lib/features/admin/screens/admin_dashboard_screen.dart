import 'package:flutter/material.dart';
import 'package:onedistrict/core/widgets/one_district_shimmer_skeleton.dart';
import 'package:provider/provider.dart';
import 'package:onedistrict/l10n/language_provider.dart';
import 'package:onedistrict/features/admin/services/analytics_service.dart';
import 'package:onedistrict/features/listings/services/contact_event_service.dart';
import 'package:onedistrict/features/listings/services/listing_expiry_service.dart';
import 'package:onedistrict/features/admin/screens/admin_listings_screen.dart';
import 'package:onedistrict/features/admin/screens/banner_manager_screen.dart';
import 'package:onedistrict/features/admin/screens/notification_center_screen.dart';
import 'package:onedistrict/features/admin/screens/reviews_admin_screen.dart';
import 'package:onedistrict/features/admin/screens/suggestions_admin_screen.dart';
import 'package:onedistrict/features/admin/screens/reset_password_admin_screen.dart';
import 'package:onedistrict/features/admin/screens/analytics_screen.dart';
import 'package:onedistrict/features/admin/screens/home_sections_admin_screen.dart';
import 'package:onedistrict/features/grocery/screens/grocery_owner_orders_screen.dart';
import 'package:onedistrict/features/events/admin/admin_events_hub_screen.dart';
import 'package:onedistrict/features/admin/screens/contact_analytics_screen.dart';
import 'package:onedistrict/features/admin/screens/store_vendors_admin_screen.dart';
import 'package:onedistrict/features/admin/screens/admin_shopping_lists_screen.dart';
import 'package:onedistrict/features/admin/screens/location_coverage_admin_screen.dart';

class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key});

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  Map<String, dynamic>? stats;
  Map<String, int> contactTotals = {'total_calls': 0, 'total_whatsapps': 0};
  Map<String, int> expiryStats = {'total': 0, 'active': 0, 'expiring_soon': 0, 'expired': 0, 'pending': 0};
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
    try {
      expiryStats = await ListingExpiryService.getExpiryStats();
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
          ? OneDistrictShimmerSkeleton.list()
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
                      Expanded(child: _statCard('${expiryStats['active']}', tr('active'), Icons.verified, const Color(0xFF16A34A))),
                      const SizedBox(width: 8),
                      Expanded(child: _statCard('${expiryStats['expiring_soon']}', tr('expiring_soon'), Icons.warning_amber, Colors.orange)),
                      const SizedBox(width: 8),
                      Expanded(child: _statCard('${expiryStats['expired']}', tr('expired'), Icons.event_busy, Colors.red)),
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
                    tr('location_coverage'),
                    Icons.map,
                    Colors.cyan,
                    tr('location_coverage_sub'),
                    () => Navigator.push(context, MaterialPageRoute(builder: (_) => const LocationCoverageAdminScreen())),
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
                    'Events & Tickets',
                    Icons.confirmation_number,
                    Colors.indigo,
                    'Events, bookings, QR scanner & reports',
                    () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminEventsHubScreen())),
                  ),
                  const SizedBox(height: 12),
                  _sectionCard(
                    tr('grocery_management'),
                    Icons.shopping_basket,
                    Colors.green,
                    tr('grocery_management_sub'),
                    () => Navigator.push(context, MaterialPageRoute(builder: (_) => const GroceryOwnerHomeScreen())),
                  ),
                  const SizedBox(height: 12),
                  _sectionCard(
                    tr('od_store_vendors'),
                    Icons.person_search,
                    Colors.lightGreen,
                    tr('od_store_vendors_sub'),
                    () => Navigator.push(context, MaterialPageRoute(builder: (_) => const StoreVendorsAdminScreen())),
                  ),
                  const SizedBox(height: 12),
                  _sectionCard(
                    tr('od_admin_shopping_lists'),
                    Icons.list_alt,
                    Colors.teal,
                    tr('od_admin_shopping_lists_sub'),
                    () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminShoppingListsScreen())),
                  ),

                ],
              ),
            ),
    );
  }

  Widget _statCard(String value, String label, IconData icon, Color color) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Column(
          children: [
            Icon(icon, color: color, size: 28),
            const SizedBox(height: 4),
            Text(value, style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: color)),
            Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionCard(String title, IconData icon, Color color, String subtitle, VoidCallback onTap) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: Colors.transparent,
          child: Icon(icon, color: color),
        ),
        title: Text(title, style: TextStyle(fontWeight: FontWeight.bold, color: scheme.onSurface)),
        subtitle: Text(subtitle, style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
        trailing: Icon(Icons.arrow_forward_ios, size: 16, color: scheme.onSurfaceVariant),
        onTap: onTap,
      ),
    );
  }
}
