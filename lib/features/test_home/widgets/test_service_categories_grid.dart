import 'package:flutter/material.dart';
import 'package:onedistrict/features/test_home/data/test_home_store.dart';
import 'package:onedistrict/features/test_home/models/test_service_models.dart';
import 'package:onedistrict/features/test_home/screens/test_category_detail_screen.dart';
import 'package:onedistrict/features/test_home/theme/test_home_theme.dart';
import 'package:onedistrict/features/test_home/widgets/combined_services_bottom_sheet.dart';

class TestServiceCategoriesGrid extends StatelessWidget {
  final ValueChanged<TestCategoryItem>? onCategoryTap;
  final VoidCallback? onSeeAllTap;
  final bool showFullList;

  const TestServiceCategoriesGrid({
    super.key,
    this.onCategoryTap,
    this.onSeeAllTap,
    this.showFullList = true,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: TestHomeStore.instance,
      builder: (context, _) {
        final store = TestHomeStore.instance;
        final enabledCategories = store.categories.where((c) => c.isEnabled).toList();

        // Filter out individual Electrician, Plumbing, & Carpentry from main grid
        // to avoid duplicate display, as they are accessed via the Combined Tile above.
        final gridCategories = enabledCategories.where((c) {
          final name = c.name.toLowerCase();
          return name != 'electrician' && name != 'plumbing' && name != 'carpentry';
        }).toList();

        final displayCategories = showFullList
            ? gridCategories
            : gridCategories.take(8).toList();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Section Header
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Our Services', style: TestTypography.sectionTitle),
                  if (onSeeAllTap != null)
                    TextButton(
                      onPressed: onSeeAllTap,
                      style: TextButton.styleFrom(
                        foregroundColor: TestColors.navy,
                        padding: EdgeInsets.zero,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'See All (${enabledCategories.length})',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(width: 4),
                          const Icon(Icons.arrow_forward_ios_rounded, size: 12),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Combined Tile: Electrician, Plumber & Carpenter
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: GestureDetector(
                onTap: () => CombinedServicesBottomSheet.show(context),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: TestColors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: TestColors.navy.withValues(alpha: 0.25), width: 1.5),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x0C0B2463),
                        blurRadius: 10,
                        offset: Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: TestColors.navy,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.home_repair_service_rounded,
                          color: Colors.white,
                          size: 26,
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Electrician, Plumber & Carpenter',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w900,
                                color: TestColors.black,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Home repairs & installations in one place',
                              style: TextStyle(
                                fontSize: 11,
                                color: TestColors.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: TestColors.navy.withValues(alpha: 0.1),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.arrow_forward_rounded,
                          color: TestColors.navy,
                          size: 18,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // 4-Column Grid for remaining categories
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: displayCategories.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 4,
                  mainAxisSpacing: 14,
                  crossAxisSpacing: 12,
                  childAspectRatio: 0.76,
                ),
                itemBuilder: (context, index) {
                  final cat = displayCategories[index];
                  return GestureDetector(
                    onTap: () {
                      if (onCategoryTap != null) {
                        onCategoryTap!(cat);
                      } else {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => TestCategoryDetailScreen(
                              categoryName: cat.name,
                            ),
                          ),
                        );
                      }
                    },
                    child: Column(
                      children: [
                        Container(
                          width: 64,
                          height: 64,
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            color: TestColors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: TestColors.cardBorder,
                              width: 1,
                            ),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x080B2463),
                                blurRadius: 8,
                                offset: Offset(0, 3),
                              ),
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(13),
                            child: Image.network(
                              cat.illustrationUrl,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => Container(
                                color: TestColors.navy.withValues(alpha: 0.1),
                                child: const Icon(Icons.home_repair_service_rounded,
                                    color: TestColors.navy),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Expanded(
                          child: Text(
                            cat.name,
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: TestColors.black,
                              height: 1.15,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}
