import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:onedistrict/app/app_router.dart';
import 'package:onedistrict/features/home/screens/home_screen.dart';
import 'package:onedistrict/features/location/providers/user_location_provider.dart';
import 'package:onedistrict/features/profile/screens/help_support_screen.dart';
import 'package:onedistrict/features/profile/screens/privacy_policy_screen.dart';
import 'package:onedistrict/features/profile/screens/terms_screen.dart';
import 'package:onedistrict/features/test_home/theme/test_home_theme.dart';

class TestAccountScreen extends StatelessWidget {
  const TestAccountScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final locationProvider = Provider.of<UserLocationProvider>(context);

    return Scaffold(
      backgroundColor: TestColors.background,
      appBar: AppBar(
        backgroundColor: TestColors.navy,
        elevation: 0,
        title: const Text(
          'My Account',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: Colors.white,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Profile Header Card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: TestColors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: TestColors.cardBorder),
              boxShadow: TestDecorations.cardShadow,
            ),
            child: Row(
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: const BoxDecoration(
                    color: TestColors.navy,
                    shape: BoxShape.circle,
                  ),
                  child: const Center(
                    child: Text(
                      'U',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'OneDistrict Customer',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: TestColors.black,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        '+91 98765 43210',
                        style: TextStyle(
                          fontSize: 12,
                          color: TestColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: TestColors.navy.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    'PRO MEMBER',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: TestColors.navy,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          // Location Section
          Container(
            decoration: BoxDecoration(
              color: TestColors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: TestColors.cardBorder),
              boxShadow: TestDecorations.cardShadow,
            ),
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.location_on_rounded,
                      color: TestColors.navy),
                  title: const Text('Saved Address',
                      style: TextStyle(
                          fontWeight: FontWeight.w700, fontSize: 14)),
                  subtitle: Text(
                      locationProvider.hasLocation
                          ? locationProvider.label
                          : 'Civil Lines, Central District',
                      style: const TextStyle(
                          fontSize: 12, color: TestColors.textMuted)),
                  trailing: const Icon(Icons.chevron_right, color: TestColors.navy),
                  onTap: () {},
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          // Help & Support Section
          Container(
            decoration: BoxDecoration(
              color: TestColors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: TestColors.cardBorder),
              boxShadow: TestDecorations.cardShadow,
            ),
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.support_agent_rounded,
                      color: TestColors.navy),
                  title: const Text('Customer Support & Help',
                      style: TextStyle(
                          fontWeight: FontWeight.w700, fontSize: 14)),
                  subtitle: const Text('24/7 instant chat & call support',
                      style: TextStyle(fontSize: 12, color: TestColors.textMuted)),
                  trailing: const Icon(Icons.chevron_right, color: TestColors.navy),
                  onTap: () => odPush(context, const HelpSupportScreen()),
                ),
                const Divider(height: 1, color: TestColors.divider),
                ListTile(
                  leading: const Icon(Icons.privacy_tip_rounded,
                      color: TestColors.navy),
                  title: const Text('Safety & Privacy Policy',
                      style: TextStyle(
                          fontWeight: FontWeight.w700, fontSize: 14)),
                  trailing: const Icon(Icons.chevron_right, color: TestColors.navy),
                  onTap: () => odPush(context, const PrivacyPolicyScreen()),
                ),
                const Divider(height: 1, color: TestColors.divider),
                ListTile(
                  leading: const Icon(Icons.description_rounded,
                      color: TestColors.navy),
                  title: const Text('Terms & Conditions',
                      style: TextStyle(
                          fontWeight: FontWeight.w700, fontSize: 14)),
                  trailing: const Icon(Icons.chevron_right, color: TestColors.navy),
                  onTap: () => odPush(context, const TermsScreen()),
                ),
                const Divider(height: 1, color: TestColors.divider),
                ListTile(
                  leading: const Icon(Icons.logout_rounded,
                      color: Colors.red),
                  title: const Text('Logout',
                      style: TextStyle(
                          fontWeight: FontWeight.w700, fontSize: 14, color: Colors.red)),
                  trailing: const Icon(Icons.chevron_right, color: Colors.red),
                  onTap: () async {
                    final confirmed = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                        title: const Text('Logout', style: TextStyle(fontWeight: FontWeight.w800)),
                        content: const Text('Are you sure you want to log out?'),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(ctx, false),
                            child: const Text('Cancel', style: TextStyle(color: Colors.blueGrey)),
                          ),
                          TextButton(
                            onPressed: () => Navigator.pop(ctx, true),
                            child: const Text('Logout', style: TextStyle(color: Colors.red, fontWeight: FontWeight.w700)),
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
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
