import 'package:flutter/material.dart';
import 'package:onedistrict/features/test_home/data/test_home_store.dart';
import 'package:onedistrict/features/test_home/models/test_service_models.dart';
import 'package:onedistrict/features/test_home/screens/test_category_detail_screen.dart';
import 'package:onedistrict/features/test_home/theme/test_home_theme.dart';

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
        final displayCategories = showFullList
            ? enabledCategories
            : enabledCategories.take(8).toList();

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
            const SizedBox(height: 14),

            // 4-Column Grid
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
