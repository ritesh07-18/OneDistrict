import 'package:flutter/material.dart';
import 'dart:async';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:onedistrict/core/constants/app_constants.dart';
import 'package:onedistrict/features/admin/screens/admin_dashboard_screen.dart';
import 'package:onedistrict/features/home/screens/home_screen.dart';
import 'package:onedistrict/features/my_listings/screens/my_listings_screen.dart';
import 'package:onedistrict/features/profile/screens/about_screen.dart';
import 'package:onedistrict/features/profile/screens/booking_guidelines_screen.dart';
import 'package:onedistrict/features/profile/screens/cancellation_refund_policy_screen.dart';
import 'package:onedistrict/features/profile/screens/contact_us_screen.dart';
import 'package:onedistrict/features/profile/screens/customer_chat_screen.dart';
import 'package:onedistrict/features/profile/screens/delete_account_screen.dart';
import 'package:onedistrict/features/profile/screens/help_support_screen.dart';
import 'package:onedistrict/features/profile/screens/privacy_policy_screen.dart';
import 'package:onedistrict/features/profile/screens/terms_screen.dart';
import 'package:onedistrict/features/test_home/screens/test_home_screen.dart';
import 'package:provider/provider.dart';
import 'package:onedistrict/l10n/language_provider.dart';
import 'package:onedistrict/core/widgets/responsive_content.dart';
import 'package:onedistrict/core/widgets/notification_settings_tile.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  String userName = '';
  StreamSubscription<AuthState>? _authSub;

  @override
  void initState() {
    super.initState();
    loadUserName();
    _authSub = Supabase.instance.client.auth.onAuthStateChange.listen((_) {
      if (mounted) {
        loadUserName();
      }
    });
  }

  @override
  void dispose() {
    _authSub?.cancel();
    super.dispose();
  }

  Future<void> loadUserName() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return;
    try {
      final data = await Supabase.instance.client
          .from('profiles')
          .select('name')
          .eq('id', user.id)
          .maybeSingle();
      final name = data?['name']?.toString().trim() ?? '';
      if (name.isNotEmpty && mounted) {
        setState(() { userName = name; });
      }
    } catch (_) {}
  }

  Future<void> logout(BuildContext context) async {
    final lang = Provider.of<LanguageProvider>(context, listen: false);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          lang.tr('logout'),
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        content: Text(lang.tr('logout_confirm')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(
              lang.tr('cancel'),
              style: const TextStyle(color: Colors.blueGrey, fontWeight: FontWeight.w600),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(
              lang.tr('logout'),
              style: const TextStyle(color: Colors.red, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    await Supabase.instance.client.auth.signOut();

    if (context.mounted) {
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const HomeScreen()),
        (route) => false,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = Supabase.instance.client.auth.currentUser;
    final isAdmin = user?.userMetadata?['is_admin'] == true ||
        (user?.email ?? '') == kAdminEmail;
    final lang = Provider.of<LanguageProvider>(context);
    final displayName = userName.isNotEmpty
        ? userName
        : (user?.userMetadata?['name']?.toString().trim().isNotEmpty == true
            ? user!.userMetadata!['name'].toString()
            : lang.tr('one_district_user'));
    final initial = displayName.toString().isNotEmpty ? displayName[0].toUpperCase() : 'U';

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Column(
        children: [
          Container(
            width: double.infinity,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF0B2463), Color(0xFF1E3A8A)],
              ),
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
            ),
            padding: const EdgeInsets.fromLTRB(20, 34, 20, 30),
            child: SafeArea(
              bottom: false,
              child: ResponsiveContent(
                maxWidth: 520,
                child: Column(
                children: [
                  CircleAvatar(
                    radius: 42,
                    backgroundColor: Colors.white,
                    child: Text(
                      initial,
                      style: const TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF0B2463),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    displayName,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    lang.tr('one_district_member'),
                    style: const TextStyle(fontSize: 13, color: Colors.white70),
                  ),
                ],
              ),
            ),
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: ResponsiveContent(
                maxWidth: 720,
                child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _sectionHeader(lang.tr('account')),
                  const SizedBox(height: 8),
                  _menuTile(
                    Icons.home_repair_service_rounded,
                    const Color(0xFF0B2463),
                    'OneDistrict Home Services',
                    () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const TestHomeScreen()),
                    ),
                  ),
                  _menuTile(
                    Icons.chat_bubble_rounded,
                    const Color(0xFF16A34A),
                    'Chat with Live Support',
                    () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const CustomerChatScreen()),
                    ),
                  ),
                  _menuTile(
                    Icons.list_alt,
                    const Color(0xFF2563EB),
                    lang.tr('my_listings'),
                    () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const MyListingsScreen()),
                    ),
                  ),
                  if (isAdmin)
                    _menuTile(
                      Icons.admin_panel_settings,
                      const Color(0xFF0B2463),
                      'Central Operations Portal (Admin)',
                      () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const AdminScreen()),
                      ),
                    ),
                  const SizedBox(height: 24),
                  _sectionHeader('LEGAL & HELP SUPPORT'),
                  const SizedBox(height: 8),
                  Card(
                    clipBehavior: Clip.antiAlias,
                    elevation: 0,
                    color: Theme.of(context).colorScheme.surface,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: ExpansionTile(
                      initiallyExpanded: true,
                      leading: const Icon(Icons.shield_rounded, color: Color(0xFF0B2463)),
                      title: const Text(
                        'Legal Documents & Support Center',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      childrenPadding: const EdgeInsets.only(bottom: 8),
                      iconColor: const Color(0xFF0B2463),
                      collapsedIconColor: const Color(0xFF0B2463),
                      children: [
                        _infoTile(Icons.help_outline_rounded, Colors.purple, 'Help & Support FAQs', () => Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const HelpSupportScreen()),
                        )),
                        _infoTile(Icons.assignment_turned_in_outlined, Colors.teal, 'Service Booking Guidelines', () => Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const BookingGuidelinesScreen()),
                        )),
                        _infoTile(Icons.receipt_long_rounded, Colors.orange, 'Cancellation & Refund Policy', () => Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const CancellationRefundPolicyScreen()),
                        )),
                        _infoTile(Icons.contact_support_outlined, const Color(0xFF0EA5E9), 'Contact Us', () => Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const ContactUsScreen()),
                        )),
                        _infoTile(Icons.privacy_tip_outlined, const Color(0xFF16A34A), lang.tr('privacy'), () => Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const PrivacyPolicyScreen()),
                        )),
                        _infoTile(Icons.description_outlined, Colors.blue, lang.tr('terms'), () => Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const TermsScreen()),
                        )),
                        _infoTile(Icons.info_outline, Colors.grey, lang.tr('about'), () => Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const AboutScreen()),
                        )),
                        _infoTile(Icons.language, const Color(0xFF7C3AED), lang.tr('language'), () => _showLanguagePicker(context)),
                        const NotificationSettingsTile(),
                        ListTile(
                          leading: const Icon(Icons.verified_user_outlined, color: Color(0xFF64748B)),
                          title: Text(
                            lang.tr('version'),
                            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                          ),
                          trailing: const Text(
                            '1.0.8 (Build 8)',
                            style: TextStyle(color: Colors.grey, fontSize: 13),
                          ),
                          dense: true,
                        ),
                        const Divider(height: 1),
                        ListTile(
                          leading: const Icon(Icons.delete_forever, color: Colors.red),
                          title: Text(
                            lang.tr('delete_account'),
                            style: const TextStyle(color: Colors.red, fontWeight: FontWeight.w600),
                          ),
                          trailing: const Icon(Icons.arrow_forward_ios, size: 14, color: Colors.grey),
                          dense: true,
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => const DeleteAccountScreen()),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton.icon(
                      onPressed: () => logout(context),
                      icon: const Icon(Icons.logout, size: 22),
                      label: Text(
                        lang.tr('logout'),
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.red,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
          ),
        ],
      ),
    );
  }

  Future<void> _showLanguagePicker(BuildContext context) async {
    final lang = Provider.of<LanguageProvider>(context, listen: false);
    final currentLang = Provider.of<LanguageProvider>(context, listen: false);
    final selected = await showDialog<String>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          lang.tr('language'),
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(dialogContext, 'en'),
            child: Row(
              children: [
                if (lang.locale.languageCode == 'en')
                  const Icon(Icons.check, color: Color(0xFF0B2463), size: 20),
                const SizedBox(width: 8),
                Text(lang.tr('english')),
              ],
            ),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(dialogContext, 'hi'),
            child: Row(
              children: [
                if (lang.locale.languageCode == 'hi')
                  const Icon(Icons.check, color: Color(0xFF0B2463), size: 20),
                const SizedBox(width: 8),
                Text(lang.tr('hindi')),
              ],
            ),
          ),
        ],
      ),
    );
    if (selected == null || !mounted) return;
    if (currentLang.locale.languageCode != selected) {
      currentLang.toggleLanguage();
    }
  }

  Widget _sectionHeader(String title) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w800,
        color: Colors.blueGrey,
        letterSpacing: 1.2,
      ),
    );
  }

  Widget _menuTile(IconData icon, Color color, String title, VoidCallback onTap) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      elevation: 0,
      color: Theme.of(context).colorScheme.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ListTile(
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: color, size: 22),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
        trailing: const Icon(Icons.arrow_forward_ios, size: 16, color: Colors.grey),
        onTap: onTap,
      ),
    );
  }

  Widget _infoTile(IconData icon, Color color, String title, VoidCallback onTap) {
    return ListTile(
      leading: Icon(icon, color: color, size: 22),
      title: Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
      trailing: const Icon(Icons.arrow_forward_ios, size: 14, color: Colors.grey),
      dense: true,
      onTap: onTap,
    );
  }
}
