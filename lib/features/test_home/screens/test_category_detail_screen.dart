import 'package:flutter/material.dart';
import 'package:onedistrict/core/services/analytics_tracker.dart';
import 'package:onedistrict/features/test_home/data/test_home_mock_data.dart';
import 'package:onedistrict/features/test_home/data/test_home_store.dart';
import 'package:onedistrict/features/test_home/data/test_service_catalog.dart';
import 'package:onedistrict/features/test_home/models/test_service_models.dart';
import 'package:onedistrict/features/test_home/screens/test_dynamic_booking_screen.dart';
import 'package:onedistrict/features/test_home/screens/test_inspection_booking_screen.dart';
import 'package:onedistrict/features/test_home/theme/test_home_theme.dart';
import 'package:onedistrict/features/test_home/widgets/cart_bottom_bar.dart';
import 'package:onedistrict/features/test_home/widgets/service_detail_bottom_sheet.dart';

class TestCategoryDetailScreen extends StatefulWidget {
  final String categoryName;

  const TestCategoryDetailScreen({super.key, required this.categoryName});

  @override
  State<TestCategoryDetailScreen> createState() => _TestCategoryDetailScreenState();
}

class _TestCategoryDetailScreenState extends State<TestCategoryDetailScreen> {
  final ScrollController _scrollController = ScrollController();
  final _store = TestHomeStore.instance;
  String _selectedSubcategoryFilter = 'All';

  @override
  void initState() {
    super.initState();
    AnalyticsTracker.instance.logCategoryView(widget.categoryName);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final catItem = TestHomeMockData.categories.firstWhere(
      (c) => c.name.toLowerCase() == widget.categoryName.toLowerCase(),
      orElse: () => TestHomeMockData.categories.first,
    );

    final allSubServices = TestServiceCatalog.getSubServices(catItem.name);
    final subcategoryShortcuts = TestServiceCatalog.subcategories[catItem.name] ?? [];
    final inspectionFee = TestServiceCatalog.getInspectionFee(catItem.name);

    final displaySubServices = _selectedSubcategoryFilter == 'All'
        ? allSubServices
        : allSubServices.where((s) => s.subcategoryName.toLowerCase() == _selectedSubcategoryFilter.toLowerCase()).toList();

    return AnimatedBuilder(
      animation: _store,
      builder: (context, _) {
        return Scaffold(
          backgroundColor: TestColors.background,
          appBar: AppBar(
            backgroundColor: TestColors.navy,
            foregroundColor: Colors.white,
            elevation: 0,
            title: Text(
              catItem.name,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
          ),
          bottomNavigationBar: const CartBottomBar(),
          body: SingleChildScrollView(
            controller: _scrollController,
            physics: const BouncingScrollPhysics(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Category Banner Card
                Container(
                  width: double.infinity,
                  color: TestColors.navy,
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.2),
                      ),
                    ),
                    child: Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.network(
                            catItem.illustrationUrl,
                            width: 64,
                            height: 64,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, _) => Container(
                              width: 64,
                              height: 64,
                              color: Colors.white.withValues(alpha: 0.2),
                              child: const Icon(Icons.home_repair_service, color: Colors.white),
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                catItem.name,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 17,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                catItem.description,
                                style: const TextStyle(
                                  color: Color(0xFFCBD5E1),
                                  fontSize: 12,
                                  height: 1.25,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Subcategory Shortcut Badges
                if (subcategoryShortcuts.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: const Text(
                      'Service Categories',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: TestColors.black,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 84,
                    child: ListView.builder(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: subcategoryShortcuts.length + 1,
                      itemBuilder: (context, index) {
                        if (index == 0) {
                          final isSelected = _selectedSubcategoryFilter == 'All';
                          return GestureDetector(
                            onTap: () {
                              AnalyticsTracker.instance.logButtonClick('Filter All - ${catItem.name}', 'CategoryDetailScreen');
                              setState(() => _selectedSubcategoryFilter = 'All');
                            },
                            child: Container(
                              margin: const EdgeInsets.only(right: 12),
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                              decoration: BoxDecoration(
                                color: isSelected ? TestColors.navy : TestColors.white,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: isSelected ? TestColors.navy : TestColors.cardBorder,
                                ),
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.grid_view_rounded,
                                    size: 22,
                                    color: isSelected ? Colors.white : TestColors.navy,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'All Services',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: isSelected ? Colors.white : TestColors.black,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }

                        final sc = subcategoryShortcuts[index - 1];
                        final isSelected = _selectedSubcategoryFilter.toLowerCase() == sc.name.toLowerCase();

                        return GestureDetector(
                          onTap: () {
                            AnalyticsTracker.instance.logButtonClick('Filter ${sc.name}', 'CategoryDetailScreen');
                            setState(() => _selectedSubcategoryFilter = sc.name);
                          },
                          child: Container(
                            margin: const EdgeInsets.only(right: 12),
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                            decoration: BoxDecoration(
                              color: isSelected ? TestColors.navy : TestColors.white,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: isSelected ? TestColors.navy : TestColors.cardBorder,
                              ),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  sc.icon ?? Icons.build_rounded,
                                  size: 22,
                                  color: isSelected ? Colors.white : TestColors.navy,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  sc.name,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: isSelected ? Colors.white : TestColors.black,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],

                const SizedBox(height: 20),

                // Inspection Visit Banner Option
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Container(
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
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: TestColors.navy.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(Icons.search_rounded, color: TestColors.navy, size: 24),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${catItem.name} Inspection Visit',
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  color: TestColors.black,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Expert diagnostic visit & estimate at ₹${inspectionFee.toStringAsFixed(0)}',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: TestColors.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        ElevatedButton(
                          onPressed: () {
                            AnalyticsTracker.instance.logButtonClick('Book Inspection - ${catItem.name}', 'CategoryDetailScreen');
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => TestInspectionBookingScreen(
                                  categoryName: catItem.name,
                                  inspectionFee: inspectionFee,
                                ),
                              ),
                            );
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: TestColors.navy,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          child: const Text('Book Visit', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 20),

                // Sub-Services List Header
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        _selectedSubcategoryFilter == 'All'
                            ? 'All ${catItem.name} Services (${displaySubServices.length})'
                            : '$_selectedSubcategoryFilter (${displaySubServices.length})',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: TestColors.black,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // Services List
                ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  itemCount: displaySubServices.length,
                  itemBuilder: (context, index) {
                    final sub = displaySubServices[index];
                    final qtyInCart = _store.getQuantityInCart(sub.id);

                    return GestureDetector(
                      onTap: () {
                        AnalyticsTracker.instance.logServiceClick(catItem.name, sub.name, sub.id);
                        ServiceDetailBottomSheet.show(context, sub);
                      },
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 14),
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: TestColors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: TestColors.cardBorder),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x08000000),
                              blurRadius: 8,
                              offset: Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    sub.name,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w800,
                                      color: TestColors.black,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '₹${sub.startingPrice.toStringAsFixed(0)} ${sub.unitLabel}',
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w900,
                                      color: TestColors.navy,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    sub.description,
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      color: TestColors.textMuted,
                                      height: 1.25,
                                    ),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),

                            // Right Image & Add/Quantity Button Stack
                            Column(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(12),
                                  child: Image.network(
                                    sub.imageUrl,
                                    width: 76,
                                    height: 76,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, _) => Container(
                                      width: 76,
                                      height: 76,
                                      color: TestColors.navy.withValues(alpha: 0.1),
                                      child: const Icon(Icons.home_repair_service, color: TestColors.navy),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                if (qtyInCart == 0)
                                  SizedBox(
                                    width: 76,
                                    height: 32,
                                    child: ElevatedButton(
                                      onPressed: () {
                                        AnalyticsTracker.instance.logButtonClick('Add to Cart - ${sub.name}', 'CategoryDetailScreen');
                                        _store.addToCart(sub);
                                      },
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: TestColors.navy,
                                        foregroundColor: Colors.white,
                                        padding: EdgeInsets.zero,
                                        elevation: 0,
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                      ),
                                      child: const Text('ADD', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900)),
                                    ),
                                  )
                                else
                                  Container(
                                    width: 76,
                                    height: 32,
                                    decoration: BoxDecoration(
                                      color: TestColors.navy,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                                      children: [
                                        InkWell(
                                          onTap: () => _store.updateCartQuantity(sub.id, qtyInCart - 1),
                                          child: const Icon(Icons.remove, size: 14, color: Colors.white),
                                        ),
                                        Text(
                                          '$qtyInCart',
                                          style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w900),
                                        ),
                                        InkWell(
                                          onTap: () => _store.addToCart(sub),
                                          child: const Icon(Icons.add, size: 14, color: Colors.white),
                                        ),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 40),
              ],
            ),
          ),
        );
      },
    );
  }
}
