import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../admin/admin_screen.dart';
import '../auth/login_screen.dart';
import '../my_listings/my_listings_screen.dart';
import 'about_screen.dart';
import 'privacy_policy_screen.dart';
import 'terms_screen.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  Future<void> logout(BuildContext context) async {
    await Supabase.instance.client.auth.signOut();

    if (context.mounted) {
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(
          builder: (_) => const LoginScreen(),
        ),
        (route) => false,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = Supabase.instance.client.auth.currentUser;

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        title: const Text('Profile'),
        backgroundColor: const Color(0xFF0A2E8A),
        foregroundColor: Colors.white,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Card(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              child: ListTile(
                leading: const CircleAvatar(
                  radius: 25,
                  child: Icon(Icons.person),
                ),
                title: const Text(
                  'OneDistrict User',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                subtitle: Text(
                  user?.email ?? 'No Email',
                ),
              ),
            ),

            const SizedBox(height: 20),

           const Align(
  alignment: Alignment.centerLeft,
  child: Text(
    'ACCOUNT',
    style: TextStyle(
      fontSize: 14,
      fontWeight: FontWeight.bold,
      color: Colors.grey,
      letterSpacing: 1,
    ),
  ),
),

const SizedBox(height: 10),

Card(
  child: ListTile(
    leading: const Icon(Icons.list_alt),
    title: const Text('My Listings'),
    trailing: const Icon(Icons.arrow_forward_ios),
    onTap: () {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) =>
              const MyListingsScreen(),
        ),
      );
    },
  ),
),

if ((user?.email ?? '') ==
    '7398500509@onedistrict.app')
  Card(
    child: ListTile(
      leading: const Icon(
        Icons.admin_panel_settings,
      ),
      title: const Text(
        'Admin Panel',
      ),
      trailing: const Icon(
        Icons.arrow_forward_ios,
      ),
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) =>
                const AdminScreen(),
          ),
        );
      },
    ),
  ),

Card(
  child: ListTile(
    leading: const Icon(Icons.logout),
    title: const Text('Logout'),
    trailing: const Icon(Icons.arrow_forward_ios),
    onTap: () => logout(context),
  ),
),

const SizedBox(height: 25),

const Align(
  alignment: Alignment.centerLeft,
  child: Text(
    'INFORMATION',
    style: TextStyle(
      fontSize: 14,
      fontWeight: FontWeight.bold,
      color: Colors.grey,
      letterSpacing: 1,
    ),
  ),
),

const SizedBox(height: 10),

Card(
  child: ListTile(
    leading: const Icon(
      Icons.info_outline,
    ),
    title: const Text(
      'About OneDistrict',
    ),
    trailing: const Icon(
      Icons.arrow_forward_ios,
    ),
    onTap: () {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) =>
              const AboutScreen(),
        ),
      );
    },
  ),
),
Card(
  child: ListTile(
    leading: const Icon(
      Icons.privacy_tip_outlined,
    ),
    title: const Text(
      'Privacy Policy',
    ),
    trailing: const Icon(
      Icons.arrow_forward_ios,
    ),
    onTap: () {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) =>
              const PrivacyPolicyScreen(),
        ),
      );
    },
  ),
),
Card(
  child: ListTile(
    leading: const Icon(
      Icons.description_outlined,
    ),
    title: const Text(
      'Terms & Conditions',
    ),
    trailing: const Icon(
      Icons.arrow_forward_ios,
    ),
    onTap: () {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) =>
              const TermsScreen(),
        ),
      );
    },
  ),
),
Card(
  child: ListTile(
    leading: const Icon(
      Icons.email_outlined,
    ),
    title: const Text(
      'Contact Us',
    ),
    subtitle: const Text(
      'ritesh@onedistrict.in',
    ),
  ),
),
          ],
        ),
      ),
    );
  }
}