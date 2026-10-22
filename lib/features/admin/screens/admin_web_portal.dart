import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:onedistrict/core/constants/app_constants.dart';
import 'package:onedistrict/l10n/language_provider.dart';
import 'package:onedistrict/features/admin/screens/admin_dashboard_screen.dart';
import 'package:onedistrict/features/admin/screens/admin_listings_screen.dart';
import 'package:onedistrict/features/admin/screens/analytics_screen.dart';
import 'package:onedistrict/features/admin/screens/banner_manager_screen.dart';
import 'package:onedistrict/features/admin/screens/contact_analytics_screen.dart';
import 'package:onedistrict/features/admin/screens/home_sections_admin_screen.dart';
import 'package:onedistrict/features/admin/screens/notification_center_screen.dart';
import 'package:onedistrict/features/admin/screens/reset_password_admin_screen.dart';
import 'package:onedistrict/features/admin/screens/reviews_admin_screen.dart';
import 'package:onedistrict/features/admin/screens/suggestions_admin_screen.dart';
import 'package:onedistrict/features/admin/screens/admin_order_management_screen.dart';
import 'package:onedistrict/features/admin/screens/admin_settlement_screen.dart';
import 'package:onedistrict/features/admin/screens/admin_delivery_partners_screen.dart';
// TICKETS-DISABLED: import kept out while the ticket feature is turned off.
// import 'package:onedistrict/features/events/admin/admin_events_hub_screen.dart';
import 'package:onedistrict/features/grocery/screens/grocery_owner_orders_screen.dart';

/// Desktop web admin console served at `/<site>/founders` (see `app.dart`).
///
/// This is the *same* admin surface as the mobile [AdminScreen], but rendered
/// as a two-pane web shell: a persistent sidebar on the left and the selected
/// section in the content pane. Because it reuses the exact same feature
/// screens and Supabase services as the phone app, every future admin feature
/// only has to be written once.
///
/// Access is gated client-side by the same rule as the phone app
/// ([kAdminEmail] or the `is_admin` user-metadata flag); the authoritative
/// check is still enforced by Supabase RLS / `public.is_admin()`.
class AdminWebPortal extends StatefulWidget {
  const AdminWebPortal({super.key});

  /// True when the current browser URL points at the founders/admin console.
  static bool isFoundersRoute() {
    final path = Uri.base.path.toLowerCase();
    return path == '/founders' || path.startsWith('/founders/');
  }

  /// The single source of truth for "is this account an admin?", mirroring the
  /// gate used on the mobile profile screen.
  static bool isAdminUser(User? user) =>
      user?.userMetadata?['is_admin'] == true ||
      (user?.email ?? '') == kAdminEmail;

  @override
  State<AdminWebPortal> createState() => _AdminWebPortalState();
}

class _AdminWebPortalState extends State<AdminWebPortal> {
  int _selected = 0;

  /// Lazily built sections. `null` means "never opened" so its `initState`
  /// network calls never fire until the admin clicks it — this is what keeps
  /// the console light on a laptop.
  final List<Widget?> _pages = List<Widget?>.filled(_sectionCount, null);

  StreamSubscription<AuthState>? _authSub;

  static const int _sectionCount = 15;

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

  List<_AdminSection> _sections(String Function(String) tr) => [
        _AdminSection(
          title: tr('admin_panel'),
          icon: Icons.dashboard_outlined,
          builder: (_) => const AdminScreen(),
        ),
        _AdminSection(
          title: tr('listing_management'),
          icon: Icons.list_alt,
          builder: (_) => const AdminListingsScreen(),
        ),
        _AdminSection(
          title: tr('banner_manager'),
          icon: Icons.view_carousel_outlined,
          builder: (_) => const BannerManagerScreen(),
        ),
        _AdminSection(
          title: tr('push_notifications'),
          icon: Icons.notifications_active_outlined,
          builder: (_) => const NotificationCenterScreen(),
        ),
        _AdminSection(
          title: tr('reviews_ratings'),
          icon: Icons.star_half,
          builder: (_) => const ReviewsAdminScreen(),
        ),
        _AdminSection(
          title: tr('suggestions_admin'),
          icon: Icons.lightbulb_outline,
          builder: (_) => const SuggestionsAdminScreen(),
        ),
        // TICKETS-DISABLED: "Events & Tickets" sidebar section hidden while
        // the ticket feature is turned off.
        // _AdminSection(
        //   title: 'Events & Tickets',
        //   icon: Icons.confirmation_number_outlined,
        //   builder: (_) => const AdminEventsHubScreen(),
        // ),
        _AdminSection(
          title: tr('grocery_management'),
          icon: Icons.shopping_basket_outlined,
          builder: (_) => const GroceryOwnerHomeScreen(),
        ),
        _AdminSection(
          title: 'Delivery Partners',
          icon: Icons.delivery_dining_outlined,
          builder: (_) => const AdminDeliveryPartnersScreen(),
        ),
        _AdminSection(
          title: tr('home_sections'),
          icon: Icons.view_week_outlined,
          builder: (_) => const HomeSectionsAdminScreen(),
        ),
        _AdminSection(
          title: tr('analytics'),
          icon: Icons.analytics_outlined,
          builder: (_) => const AnalyticsScreen(),
        ),
        _AdminSection(
          title: tr('call_whatsapp_analytics'),
          icon: Icons.phone_in_talk_outlined,
          builder: (_) => const ContactAnalyticsScreen(),
        ),
        _AdminSection(
          title: tr('reset_password_admin'),
          icon: Icons.lock_reset_outlined,
          builder: (_) => const ResetPasswordAdminScreen(),
        ),
        _AdminSection(
          title: tr('order_management'),
          icon: Icons.receipt_long_outlined,
          builder: (_) => const AdminOrderManagementScreen(),
        ),
        _AdminSection(
          title: tr('transactions_settlement'),
          icon: Icons.account_balance_outlined,
          builder: (_) => const AdminSettlementScreen(),
        ),
      ];

  @override
  Widget build(BuildContext context) {
    final tr = Provider.of<LanguageProvider>(context).tr;

    if (_user == null) {
      return _AdminLoginView(onSignedIn: () => setState(() {}));
    }
    if (!AdminWebPortal.isAdminUser(_user)) {
      return _AccessDeniedView(onSignOut: _signOut);
    }

    final sections = _sections(tr);
    _pages[_selected] ??= sections[_selected].builder(context);

    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F9),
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
            const VerticalDivider(width: 1, thickness: 1),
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
  final Widget Function(BuildContext context) builder;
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

  static const Color _bg = Color(0xFF0F172A);
  static const Color _accent = Color(0xFF3B82F6);

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 264,
      color: _bg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.asset(
                    'assets/images/logo.png',
                    height: 36,
                    width: 36,
                    fit: BoxFit.cover,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'OneDistrict',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        'Founder Console',
                        style: TextStyle(
                          color: Color(0xFF94A3B8),
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: Color(0xFF1E293B)),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
              itemCount: sections.length,
              itemBuilder: (context, i) {
                final active = i == selected;
                final section = sections[i];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Material(
                    color: active
                        ? Colors.white.withValues(alpha: 0.10)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(10),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () => onSelect(i),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 11),
                        child: Row(
                          children: [
                            Icon(
                              section.icon,
                              size: 20,
                              color: active ? _accent : const Color(0xFF94A3B8),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                section.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: active
                                      ? Colors.white
                                      : const Color(0xFFCBD5E1),
                                  fontSize: 13.5,
                                  fontWeight:
                                      active ? FontWeight.w700 : FontWeight.w500,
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
          const Divider(height: 1, color: Color(0xFF1E293B)),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
            child: Row(
              children: [
                const Icon(Icons.verified_user_outlined,
                    size: 18, color: Color(0xFF64748B)),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    email,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFF94A3B8),
                      fontSize: 12,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Sign out',
                  onPressed: onSignOut,
                  icon: const Icon(Icons.logout, size: 18),
                  color: const Color(0xFFCBD5E1),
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
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF0F172A), Color(0xFF1E3A8A)],
          ),
        ),
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Card(
                elevation: 16,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: Image.asset(
                            'assets/images/logo.png',
                            height: 64,
                            width: 64,
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Founder Console',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Admin access only',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.blueGrey, fontSize: 13),
                      ),
                      const SizedBox(height: 24),
                      TextField(
                        controller: _phone,
                        keyboardType: TextInputType.phone,
                        decoration: InputDecoration(
                          labelText: 'Phone number',
                          prefixIcon: const Icon(Icons.phone_outlined),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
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
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          suffixIcon: IconButton(
                            icon: Icon(
                              _obscure ? Icons.visibility_off : Icons.visibility,
                            ),
                            onPressed: () =>
                                setState(() => _obscure = !_obscure),
                          ),
                        ),
                      ),
                      if (_error.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 10),
                          decoration: BoxDecoration(
                            color: Colors.red.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.error_outline,
                                  color: Colors.red, size: 18),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _error,
                                  style: const TextStyle(
                                    color: Colors.red,
                                    fontSize: 12.5,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 22),
                      SizedBox(
                        height: 50,
                        child: ElevatedButton(
                          onPressed: _loading ? null : _login,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF2563EB),
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: _loading
                              ? const SizedBox(
                                  height: 20,
                                  width: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Text(
                                  'Sign in',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                        ),
                      ),
                    ],
                  ),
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
      backgroundColor: const Color(0xFF0F172A),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.gpp_maybe_outlined,
                    color: Color(0xFFF87171), size: 64),
                const SizedBox(height: 16),
                const Text(
                  'Access denied',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'You are signed in, but this account is not an admin. '
                  'Sign out and use an admin account to continue.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Color(0xFF94A3B8), fontSize: 13.5),
                ),
                const SizedBox(height: 22),
                ElevatedButton.icon(
                  onPressed: onSignOut,
                  icon: const Icon(Icons.logout),
                  label: const Text('Sign out'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2563EB),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 20, vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
