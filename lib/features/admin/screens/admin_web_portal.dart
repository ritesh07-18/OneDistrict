import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:onedistrict/core/constants/app_constants.dart';
import 'package:onedistrict/features/admin/screens/admin_service_partners_screen.dart';
import 'package:onedistrict/features/test_home/admin/views/admin_account_deletions_view.dart';
import 'package:onedistrict/features/test_home/admin/views/admin_booking_details_drawer.dart';
import 'package:onedistrict/features/test_home/admin/views/admin_operations_queue_view.dart';
import 'package:onedistrict/features/test_home/admin/views/admin_support_inbox_view.dart';
import 'package:onedistrict/features/test_home/admin/views/admin_user_analytics_view.dart';
import 'package:onedistrict/features/test_home/admin/views/test_admin_bookings_management_view.dart';
import 'package:onedistrict/features/test_home/admin/views/test_admin_category_management_view.dart';
import 'package:onedistrict/features/test_home/admin/views/test_admin_operations_views.dart';
import 'package:onedistrict/features/test_home/admin/views/test_admin_overview_view.dart';
import 'package:onedistrict/features/test_home/admin/views/test_admin_pricing_management_view.dart';
import 'package:onedistrict/features/test_home/admin/views/test_admin_services_management_view.dart';
import 'package:onedistrict/features/test_home/admin/views/admin_partner_verification_view.dart';
import 'package:onedistrict/features/test_home/theme/test_home_theme.dart';

class AdminWebPortal extends StatefulWidget {
  const AdminWebPortal({super.key});

  static bool isFoundersRoute() {
    final path = Uri.base.path.toLowerCase();
    return path == '/founders' || path.startsWith('/founders/');
  }

  static bool isAdminUser(User? user) =>
      user?.userMetadata?['is_admin'] == true ||
      (user?.email ?? '') == kAdminEmail;

  @override
  State<AdminWebPortal> createState() => _AdminWebPortalState();
}

class _AdminWebPortalState extends State<AdminWebPortal> {
  int _selected = 0;
  static const int _sectionCount = 15;
  final List<Widget?> _pages = List<Widget?>.filled(_sectionCount, null);
  StreamSubscription<AuthState>? _authSub;

  User? get _user => Supabase.instance.client.auth.currentUser;

  @override
  void initState() {
    super.initState();
    _authSub = Supabase.instance.client.auth.onAuthStateChange.listen((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _authSub?.cancel();
    super.dispose();
  }

  Future<void> _signOut() async {
    await Supabase.instance.client.auth.signOut();
  }

  List<_AdminSection> get _sections => const [
        _AdminSection(title: 'Overview Dashboard', icon: Icons.grid_view_rounded, builder: TestAdminOverviewView.new),
        _AdminSection(title: 'User Analytics & Heatmaps', icon: Icons.insights_rounded, builder: AdminUserAnalyticsView.new),
        _AdminSection(title: 'Support Live Chat', icon: Icons.chat_rounded, builder: AdminSupportInboxView.new),
        _AdminSection(title: 'All Bookings', icon: Icons.receipt_long_rounded, builder: TestAdminBookingsManagementView.new),
        _AdminSection(title: 'Operational Queues', icon: Icons.alt_route_rounded, builder: AdminOperationsQueueView.new),
        _AdminSection(title: 'Account Deletions', icon: Icons.delete_forever_rounded, builder: AdminAccountDeletionsView.new),
        _AdminSection(title: 'Partner Verification', icon: Icons.verified_user_rounded, builder: AdminServicePartnersScreen.new),
        _AdminSection(title: 'Professionals & Skills', icon: Icons.badge_rounded, builder: AdminServicePartnersScreen.new),
        _AdminSection(title: 'Categories & Services', icon: Icons.category_rounded, builder: TestAdminCategoryManagementView.new),
        _AdminSection(title: 'Availability & Slots', icon: Icons.schedule_rounded, builder: TestAdminAvailabilityView.new),
        _AdminSection(title: 'Quotations & Materials', icon: Icons.request_quote_rounded, builder: TestAdminQuotationsView.new),
        _AdminSection(title: 'Payments & Refunds', icon: Icons.payments_rounded, builder: TestAdminPaymentsView.new),
        _AdminSection(title: 'Reviews & Ratings', icon: Icons.star_rounded, builder: TestAdminReviewsView.new),
        _AdminSection(title: 'Settings & Audit Logs', icon: Icons.admin_panel_settings_rounded, builder: TestAdminSettingsView.new),
      ];

  @override
  Widget build(BuildContext context) {
    if (_user == null) {
      return _AdminLoginView(onSignedIn: () => setState(() {}));
    }
    if (!AdminWebPortal.isAdminUser(_user)) {
      return _AccessDeniedView(onSignOut: _signOut);
    }

    final sections = _sections;
    _pages[_selected] ??= sections[_selected].builder();

    return Scaffold(
      backgroundColor: TestColors.background,
      body: SafeArea(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _AdminSidebar(
              sections: sections,
              selected: _selected,
              onSelect: (i) => setState(() => _selected = i),
              email: _user?.email ?? '',
              onSignOut: _signOut,
            ),
            const VerticalDivider(width: 1, thickness: 1, color: TestColors.cardBorder),
            Expanded(
              child: Column(
                children: [
                  // Top Global Operations Navigation Bar
                  Container(
                    height: 64,
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    decoration: const BoxDecoration(
                      color: TestColors.white,
                      border: Border(bottom: BorderSide(color: TestColors.cardBorder)),
                    ),
                    child: Row(
                      children: [
                        const Text(
                          'OneDistrict Centralized Operations Portal',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: TestColors.black),
                        ),
                        const SizedBox(width: 24),
                        Expanded(
                          child: Container(
                            height: 38,
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            decoration: BoxDecoration(
                              color: TestColors.background,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Row(
                              children: [
                                Icon(Icons.search, size: 18, color: TestColors.textMuted),
                                SizedBox(width: 8),
                                Text(
                                  'Search across 13 active categories, jobs, deletion requests, live support chats...',
                                  style: TextStyle(fontSize: 12, color: TestColors.textMuted),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 24),
                        IconButton(
                          icon: const Icon(Icons.notifications_none_rounded, color: TestColors.navy),
                          onPressed: () {},
                        ),
                        const SizedBox(width: 12),
                        CircleAvatar(
                          radius: 16,
                          backgroundColor: TestColors.navy,
                          child: Text(_user?.email?[0].toUpperCase() ?? 'A', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                        ),
                      ],
                    ),
                  ),

                  // Main View Content
                  Expanded(
                    child: IndexedStack(
                      index: _selected,
                      children: [
                        for (var i = 0; i < _pages.length; i++)
                          _pages[i] ?? const SizedBox.shrink(),
                      ],
                    ),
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

class _AdminSection {
  const _AdminSection({
    required this.title,
    required this.icon,
    required this.builder,
  });

  final String title;
  final IconData icon;
  final Widget Function() builder;
}

class _AdminSidebar extends StatelessWidget {
  const _AdminSidebar({
    required this.sections,
    required this.selected,
    required this.onSelect,
    required this.email,
    required this.onSignOut,
  });

  final List<_AdminSection> sections;
  final int selected;
  final ValueChanged<int> onSelect;
  final String email;
  final Future<void> Function() onSignOut;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 260,
      color: TestColors.navy,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(10)),
                  child: const Icon(Icons.home_repair_service_rounded, color: Colors.white, size: 20),
                ),
                const SizedBox(width: 12),
                const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('OneDistrict', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w900)),
                    Text('Central Operations Portal', style: TextStyle(color: Color(0xFFCBD5E1), fontSize: 10, fontWeight: FontWeight.w600)),
                  ],
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: Color(0xFF1E3A8A)),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
              itemCount: sections.length,
              itemBuilder: (context, i) {
                final active = i == selected;
                final section = sections[i];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Material(
                    color: active ? Colors.white.withValues(alpha: 0.15) : Colors.transparent,
                    borderRadius: BorderRadius.circular(8),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: () => onSelect(i),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        child: Row(
                          children: [
                            Icon(section.icon, size: 18, color: active ? Colors.white : const Color(0xFFCBD5E1)),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                section.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: active ? Colors.white : const Color(0xFFE2E8F0),
                                  fontSize: 12.5,
                                  fontWeight: active ? FontWeight.w800 : FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const Divider(height: 1, color: Color(0xFF1E3A8A)),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
            child: Row(
              children: [
                const Icon(Icons.verified_user_rounded, size: 18, color: Colors.white),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    email,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontSize: 11),
                  ),
                ),
                IconButton(
                  tooltip: 'Sign out',
                  onPressed: onSignOut,
                  icon: const Icon(Icons.logout, size: 18),
                  color: Colors.white,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AdminLoginView extends StatefulWidget {
  const _AdminLoginView({required this.onSignedIn});
  final VoidCallback onSignedIn;

  @override
  State<_AdminLoginView> createState() => _AdminLoginViewState();
}

class _AdminLoginViewState extends State<_AdminLoginView> {
  final _phone = TextEditingController();
  final _password = TextEditingController();
  bool _loading = false;
  bool _obscure = true;
  String _error = '';

  @override
  void dispose() {
    _phone.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    final phone = _phone.text.trim();
    if (!RegExp(r'^[0-9]{10}$').hasMatch(phone)) {
      setState(() => _error = 'Enter a valid 10-digit phone number');
      return;
    }
    setState(() {
      _loading = true;
      _error = '';
    });
    try {
      await Supabase.instance.client.auth.signInWithPassword(
        email: '$phone@$kAuthEmailDomain',
        password: _password.text.trim(),
      );
      final user = Supabase.instance.client.auth.currentUser;
      if (!AdminWebPortal.isAdminUser(user)) {
        await Supabase.instance.client.auth.signOut();
        if (mounted) {
          setState(() {
            _loading = false;
            _error = 'This account does not have admin access.';
          });
        }
        return;
      }
      if (mounted) widget.onSignedIn();
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Invalid phone number or password.';
        });
      }
      return;
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: TestColors.navy,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Card(
              elevation: 16,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Center(
                      child: Icon(Icons.home_repair_service_rounded, size: 56, color: TestColors.navy),
                    ),
                    const SizedBox(height: 16),
                    const Text('OneDistrict Operations Portal', textAlign: TextAlign.center, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: TestColors.black)),
                    const SizedBox(height: 4),
                    const Text('Central Service Operations Login', textAlign: TextAlign.center, style: TextStyle(color: TestColors.textMuted, fontSize: 13)),
                    const SizedBox(height: 24),
                    TextField(
                      controller: _phone,
                      keyboardType: TextInputType.phone,
                      decoration: InputDecoration(
                        labelText: 'Phone number',
                        prefixIcon: const Icon(Icons.phone_outlined),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _password,
                      obscureText: _obscure,
                      onSubmitted: (_) => _login(),
                      decoration: InputDecoration(
                        labelText: 'Password',
                        prefixIcon: const Icon(Icons.lock_outline),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        suffixIcon: IconButton(
                          icon: Icon(_obscure ? Icons.visibility_off : Icons.visibility),
                          onPressed: () => setState(() => _obscure = !_obscure),
                        ),
                      ),
                    ),
                    if (_error.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      Text(_error, style: const TextStyle(color: Colors.red, fontSize: 12.5)),
                    ],
                    const SizedBox(height: 22),
                    SizedBox(
                      height: 50,
                      child: ElevatedButton(
                        onPressed: _loading ? null : _login,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: TestColors.navy,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        child: _loading ? const CircularProgressIndicator(color: Colors.white) : const Text('Sign in', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AccessDeniedView extends StatelessWidget {
  const _AccessDeniedView({required this.onSignOut});
  final Future<void> Function() onSignOut;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: TestColors.navy,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.gpp_maybe_outlined, color: Colors.white, size: 64),
              const SizedBox(height: 16),
              const Text('Access Denied', style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              const Text('Sign in using an admin account to access the OneDistrict Operations Portal.', style: TextStyle(color: Color(0xFFCBD5E1), fontSize: 13.5)),
              const SizedBox(height: 22),
              ElevatedButton.icon(
                onPressed: onSignOut,
                icon: const Icon(Icons.logout),
                label: const Text('Sign Out'),
                style: ElevatedButton.styleFrom(backgroundColor: Colors.white, foregroundColor: TestColors.navy),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
