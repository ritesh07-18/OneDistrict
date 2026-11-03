import 'package:flutter/material.dart';
import 'package:onedistrict/features/test_home/models/test_service_models.dart';
import 'package:onedistrict/features/test_home/screens/test_category_detail_screen.dart';
import 'package:onedistrict/features/test_home/theme/test_home_theme.dart';
import 'package:onedistrict/features/test_home/widgets/test_banner_carousel.dart';
import 'package:onedistrict/features/test_home/widgets/test_home_header.dart';
import 'package:onedistrict/features/test_home/widgets/test_popular_services_section.dart';
import 'package:onedistrict/features/test_home/widgets/test_service_categories_grid.dart';
import 'package:onedistrict/features/test_home/widgets/test_spotlight_section.dart';
import 'package:onedistrict/features/test_home/widgets/test_trust_quality_section.dart';

class TestHomeDashboard extends StatelessWidget {
  final VoidCallback? onSeeAllCategories;
  final ValueChanged<int>? onTabChangeRequested;

  const TestHomeDashboard({
    super.key,
    this.onSeeAllCategories,
    this.onTabChangeRequested,
  });

  void _openCategoryPage(BuildContext context, String categoryName) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TestCategoryDetailScreen(
          categoryName: categoryName,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: TestColors.background,
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Column(
          children: [
            // Top Deep Navy Header
            TestHomeHeader(
              onCategorySelected: (cat) => _openCategoryPage(context, cat.name),
              onProfileTap: () {
                if (onTabChangeRequested != null) {
                  onTabChangeRequested!(3); // Switch to Account tab
                }
              },
            ),
            const SizedBox(height: 18),

            // Promotional Banners
            TestBannerCarousel(
              onBannerTap: (banner) => _openCategoryPage(
                context,
                banner.targetCategory ?? 'Electrician',
              ),
            ),
            const SizedBox(height: 24),

            // Main 16 Service Categories Grid
            TestServiceCategoriesGrid(
              onSeeAllTap: onSeeAllCategories,
              onCategoryTap: (cat) => _openCategoryPage(context, cat.name),
            ),
            const SizedBox(height: 24),

            // In the Spotlight Section
            TestSpotlightSection(
              onSpotlightTap: (item) => _openCategoryPage(context, item.categoryName),
            ),
            const SizedBox(height: 24),

            // Popular Services Section
            TestPopularServicesSection(
              onServiceTap: (service) => _openCategoryPage(context, service.categoryName),
            ),
            const SizedBox(height: 20),

            // Trust & Quality Section
            const TestTrustQualitySection(),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }
}
