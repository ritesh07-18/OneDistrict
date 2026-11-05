import 'package:flutter/material.dart';
import 'package:onedistrict/features/test_home/data/test_home_store.dart';
import 'package:onedistrict/features/test_home/data/test_service_catalog.dart';
import 'package:onedistrict/features/test_home/models/test_service_models.dart';
import 'package:onedistrict/features/test_home/screens/test_category_detail_screen.dart';
import 'package:onedistrict/features/test_home/screens/test_dynamic_booking_screen.dart';
import 'package:onedistrict/features/test_home/theme/test_home_theme.dart';

class CombinedServicesBottomSheet extends StatelessWidget {
  const CombinedServicesBottomSheet({super.key});

  static void show(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const CombinedServicesBottomSheet(),
    );
  }

  void _onCardTap(BuildContext context, CombinedServiceCardItem card) {
    Navigator.pop(context); // Close bottom sheet first

    if (card.targetServiceId != null) {
      final catalogList = TestServiceCatalog.catalog[card.targetCategory] ?? [];
      final match = catalogList.firstWhere(
        (s) => s.id == card.targetServiceId,
        orElse: () => catalogList.isNotEmpty ? catalogList.first : TestServiceCatalog.catalog['Electrician']!.first,
      );

      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => TestDynamicBookingScreen(subService: match),
        ),
      );
    } else {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => TestCategoryDetailScreen(categoryName: card.targetCategory),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final groups = TestHomeStore.instance.combinedServiceGroups;

    return Container(
      height: MediaQuery.of(context).size.height * 0.85,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Expanded(
                child: Text(
                  'Electrician, Plumber & Carpenter',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    color: TestColors.black,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close_rounded, color: TestColors.black),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          const Divider(height: 16),

          // Body Content
          Expanded(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ...groups.map((group) => Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            group.title,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                              color: TestColors.black,
                            ),
                          ),
                          const SizedBox(height: 12),

                          // 3-Column Grid
                          GridView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: group.items.length,
                            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 3,
                              mainAxisSpacing: 14,
                              crossAxisSpacing: 12,
                              childAspectRatio: 0.82,
                            ),
                            itemBuilder: (ctx, idx) {
                              final item = group.items[idx];
                              return GestureDetector(
                                onTap: () => _onCardTap(context, item),
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF8FAFC),
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(color: TestColors.cardBorder),
                                  ),
                                  padding: const EdgeInsets.all(8),
                                  child: Column(
                                    children: [
                                      Expanded(
                                        child: ClipRRect(
                                          borderRadius: BorderRadius.circular(12),
                                          child: Image.network(
                                            item.imageUrl,
                                            width: double.infinity,
                                            fit: BoxFit.cover,
                                            errorBuilder: (_, __, _) => Container(
                                              color: TestColors.navy.withValues(alpha: 0.1),
                                              child: const Icon(
                                                Icons.build_rounded,
                                                color: TestColors.navy,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        item.name,
                                        style: const TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w800,
                                          color: TestColors.black,
                                          height: 1.15,
                                        ),
                                        textAlign: TextAlign.center,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                          const SizedBox(height: 24),
                        ],
                      )),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
