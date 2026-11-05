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

  static final TestCategoryItem combinedTileItem = TestCategoryItem(
    id: 'cat_combined_epc',
    name: 'Electrician, Plumber & Carpenter',
    illustrationUrl: 'https://images.unsplash.com/photo-1581092335397-9583fe92d232?w=500&auto=format&fit=crop&q=80',
    description: 'Home repairs & installations in one place',
  );

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: TestHomeStore.instance,
      builder: (context, _) {
        final store = TestHomeStore.instance;
        final enabledCategories = store.categories.where((c) => c.isEnabled).toList();

        // Filter out individual Electrician, Plumbing, & Carpentry from main grid
        final otherCategories = enabledCategories.where((c) {
          final name = c.name.toLowerCase();
          return name != 'electrician' && name != 'plumbing' && name != 'carpentry';
        }).toList();

        // Place Combined Tile alongside Women's Salon, Makeup, CCTV as requested
        // Order: Women's Salon, Makeup, CCTV, Combined Tile, then remaining categories
        final List<TestCategoryItem> gridItems = [];

        final salonIdx = otherCategories.indexWhere((c) => c.name.toLowerCase().contains('salon'));
        final makeupIdx = otherCategories.indexWhere((c) => c.name.toLowerCase().contains('makeup'));
        final cctvIdx = otherCategories.indexWhere((c) => c.name.toLowerCase().contains('cctv'));

        // Insert first batch
        final topThree = <TestCategoryItem>[];
        if (salonIdx >= 0) topThree.add(otherCategories[salonIdx]);
        if (makeupIdx >= 0) topThree.add(otherCategories[makeupIdx]);
        if (cctvIdx >= 0) topThree.add(otherCategories[cctvIdx]);

        for (final item in topThree) {
          gridItems.add(item);
        }

        // Insert Combined Tile
        gridItems.add(combinedTileItem);

        // Append remaining categories
        for (final item in otherCategories) {
          if (!gridItems.contains(item)) {
            gridItems.add(item);
          }
        }

        final displayCategories = showFullList
            ? gridItems
            : gridItems.take(8).toList();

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

            // 4-Column Grid for all service category tiles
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
                  final isCombinedTile = cat.id == 'cat_combined_epc';

                  return GestureDetector(
                    onTap: () {
                      if (isCombinedTile) {
                        CombinedServicesBottomSheet.show(context);
                      } else if (onCategoryTap != null) {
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
                              color: isCombinedTile
                                  ? TestColors.navy.withValues(alpha: 0.3)
                                  : TestColors.cardBorder,
                              width: isCombinedTile ? 1.5 : 1.0,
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
                            child: isCombinedTile
                                ? Container(
                                    color: TestColors.navy,
                                    child: const Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          Icons.home_repair_service_rounded,
                                          color: Colors.white,
                                          size: 26,
                                        ),
                                      ],
                                    ),
                                  )
                                : Image.network(
                                    cat.illustrationUrl,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, _, _) => Container(
                                      color: TestColors.navy.withValues(alpha: 0.1),
                                      child: const Icon(
                                        Icons.home_repair_service_rounded,
                                        color: TestColors.navy,
                                      ),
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
