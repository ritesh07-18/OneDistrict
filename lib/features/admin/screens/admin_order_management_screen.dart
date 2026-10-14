import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:onedistrict/l10n/language_provider.dart';
import 'package:onedistrict/features/admin/screens/admin_promo_dashboard_screen.dart';
import 'package:onedistrict/features/admin/screens/admin_coupons_screen.dart';
import 'package:onedistrict/features/admin/screens/admin_promotions_addons_screen.dart';
import 'package:onedistrict/features/admin/screens/admin_margin_report_screen.dart';

/// Single hub that groups every order-side promotion tool: coupon and campaign
/// analytics, the coupon catalogue, and the campaign / delivery-pricing rules.
/// Keeps the admin surface tidy — one entry point instead of three separate
/// sidebar items.
class AdminOrderManagementScreen extends StatelessWidget {
  const AdminOrderManagementScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final tr = Provider.of<LanguageProvider>(context).tr;
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Text(tr('order_management')),
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _HubCard(
            title: tr('promo_dashboard'),
            subtitle: tr('promo_dashboard_sub'),
            icon: Icons.insights_outlined,
            color: Colors.deepOrange,
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const AdminPromoDashboardScreen()),
            ),
          ),
          const SizedBox(height: 12),
          _HubCard(
            title: tr('promo_coupons'),
            subtitle: tr('promo_coupons_sub'),
            icon: Icons.local_offer_outlined,
            color: Colors.pink,
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const AdminCouponsScreen()),
            ),
          ),
          const SizedBox(height: 12),
          _HubCard(
            title: tr('promo_campaigns_delivery'),
            subtitle: tr('promo_campaigns_delivery_sub'),
            icon: Icons.delivery_dining_outlined,
            color: Colors.brown,
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const AdminPromotionsAddonsScreen()),
            ),
          ),
          const SizedBox(height: 12),
          _HubCard(
            title: tr('od_margin_report'),
            subtitle: tr('od_margin_report_sub'),
            icon: Icons.trending_up,
            color: const Color(0xFF16A34A),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const AdminMarginReportScreen()),
            ),
          ),
        ],
      ),
    );
  }
}

class _HubCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  const _HubCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: color.withValues(alpha: 0.12),
          child: Icon(icon, color: color),
        ),
        title: Text(title,
            style: TextStyle(fontWeight: FontWeight.bold, color: scheme.onSurface)),
        subtitle: Text(subtitle,
            style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
        trailing:
            Icon(Icons.arrow_forward_ios, size: 16, color: scheme.onSurfaceVariant),
        onTap: onTap,
      ),
    );
  }
}
