import 'package:flutter/material.dart';
import 'package:onedistrict/features/test_home/screens/test_account_screen.dart';
import 'package:onedistrict/features/test_home/screens/test_all_services_screen.dart';
import 'package:onedistrict/features/test_home/screens/test_bookings_screen.dart';
import 'package:onedistrict/features/test_home/screens/test_home_dashboard.dart';
import 'package:onedistrict/features/test_home/theme/test_home_theme.dart';
import 'package:onedistrict/features/auth/utils/auth_gate.dart';

/// Experimental Home Screen for OneDistrict.
/// 100% isolated from the production home screen.
class TestHomeScreen extends StatefulWidget {
  final int initialTab;

  const TestHomeScreen({super.key, this.initialTab = 0});

  @override
  State<TestHomeScreen> createState() => _TestHomeScreenState();
}

class _TestHomeScreenState extends State<TestHomeScreen> {
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialTab.clamp(0, 3);
  }

  void _onTabTapped(int index) async {
    if (index == 1 || index == 3) {
      final ok = await requireLogin(context);
      if (!ok || !mounted) return;
    }
    
    setState(() {
      _currentIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      TestHomeDashboard(
        onSeeAllCategories: () => _onTabTapped(2), // Switch to All Services tab
        onTabChangeRequested: _onTabTapped,
      ),
      const TestBookingsScreen(),
      const TestAllServicesScreen(),
      const TestAccountScreen(),
    ];

    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: pages,
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: TestColors.white,
          border: Border(
            top: BorderSide(
              color: TestColors.cardBorder,
              width: 1,
            ),
          ),
          boxShadow: [
            BoxShadow(
              color: Color(0x0F0B2463),
              blurRadius: 12,
              offset: Offset(0, -4),
            ),
          ],
        ),
        child: BottomNavigationBar(
          currentIndex: _currentIndex,
          onTap: _onTabTapped,
          type: BottomNavigationBarType.fixed,
          backgroundColor: TestColors.white,
          selectedItemColor: TestColors.navy,
          unselectedItemColor: TestColors.inactiveTab,
          selectedFontSize: 11,
          unselectedFontSize: 11,
          selectedLabelStyle: const TextStyle(
            fontWeight: FontWeight.w800,
            letterSpacing: 0.1,
          ),
          unselectedLabelStyle: const TextStyle(
            fontWeight: FontWeight.w600,
          ),
          elevation: 0,
          items: const [
            BottomNavigationBarItem(
              icon: Icon(Icons.home_outlined),
              activeIcon: Icon(Icons.home_rounded),
              label: 'Home',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.calendar_today_outlined),
              activeIcon: Icon(Icons.calendar_today_rounded),
              label: 'My Bookings',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.grid_view_outlined),
              activeIcon: Icon(Icons.grid_view_rounded),
              label: 'All Services',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.person_outline_rounded),
              activeIcon: Icon(Icons.person_rounded),
              label: 'Account',
            ),
          ],
        ),
      ),
    );
  }
}
