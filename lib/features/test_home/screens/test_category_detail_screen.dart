import 'package:flutter/material.dart';
import 'package:onedistrict/features/test_home/data/test_home_mock_data.dart';
import 'package:onedistrict/features/test_home/data/test_service_catalog.dart';
import 'package:onedistrict/features/test_home/screens/test_dynamic_booking_screen.dart';
import 'package:onedistrict/features/test_home/screens/test_inspection_booking_screen.dart';
import 'package:onedistrict/features/test_home/screens/test_service_detail_screen.dart';
import 'package:onedistrict/features/test_home/theme/test_home_theme.dart';

class TestCategoryDetailScreen extends StatelessWidget {
  final String categoryName;

  const TestCategoryDetailScreen({super.key, required this.categoryName});

  @override
  Widget build(BuildContext context) {
    final catItem = TestHomeMockData.categories.firstWhere(
      (c) => c.name.toLowerCase() == categoryName.toLowerCase(),
      orElse: () => TestHomeMockData.categories.first,
    );

    final subServices = TestServiceCatalog.getSubServices(catItem.name);
    final inspectionFee = TestServiceCatalog.getInspectionFee(catItem.name);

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
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Category Hero Banner
            SizedBox(
              height: 160,
              width: double.infinity,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.network(
                    catItem.illustrationUrl,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, _) => Container(
                      color: TestColors.navy,
                    ),
                  ),
                  Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          TestColors.navy.withValues(alpha: 0.6),
                          TestColors.black.withValues(alpha: 0.85),
                        ],
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(20.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Text(
                          catItem.name,
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          catItem.description,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFFE2E8F0),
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
            const SizedBox(height: 16),

            // "Not Sure What the Problem Is?" Diagnostic Visit Section
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 16),
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: TestColors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: TestColors.navy.withValues(alpha: 0.2),
                  width: 1.5,
                ),
                boxShadow: TestDecorations.cardShadow,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: TestColors.navy,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.search_rounded,
                          color: Colors.white,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Not Sure What the Problem Is?',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: TestColors.black,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Technician visit & inspection before repair work',
                              style: TextStyle(
                                fontSize: 11,
                                color: TestColors.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Book a professional visit. Our technician will inspect the issue and provide an itemized quotation before starting any repair.',
                    style: TextStyle(
                      fontSize: 12,
                      color: TestColors.black,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    height: 44,
                    child: ElevatedButton(
                      onPressed: () {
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
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.build_rounded, size: 16),
                          const SizedBox(width: 8),
                          Text(
                            'Book Inspection Visit • ₹${inspectionFee.toStringAsFixed(0)}',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Select Specific Service Section Header
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Select Service',
                    style: TestTypography.sectionTitle,
                  ),
                  Text(
                    '${subServices.length} Options',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: TestColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Sub Services List
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: subServices.length,
              itemBuilder: (context, index) {
                final sub = subServices[index];
                return Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: TestColors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: TestColors.cardBorder,
                      width: 1,
                    ),
                    boxShadow: TestDecorations.cardShadow,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Sub-service Image
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.network(
                          sub.imageUrl,
                          width: 80,
                          height: 80,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, _) => Container(
                            width: 80,
                            height: 80,
                            color: TestColors.navy.withValues(alpha: 0.1),
                            child: const Icon(
                              Icons.home_repair_service_rounded,
                              color: TestColors.navy,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),

                      // Text Content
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
                            const SizedBox(height: 3),
                            Text(
                              sub.description,
                              style: const TextStyle(
                                fontSize: 11,
                                color: TestColors.textMuted,
                                height: 1.25,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 8),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Starts at',
                                      style: TextStyle(
                                        fontSize: 9,
                                        color: TestColors.textMuted,
                                      ),
                                    ),
                                    Text(
                                      '₹${sub.startingPrice.toStringAsFixed(0)}',
                                      style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w900,
                                        color: TestColors.navy,
                                      ),
                                    ),
                                  ],
                                ),
                                SizedBox(
                                  height: 32,
                                  child: ElevatedButton(
                                    onPressed: () {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) => TestDynamicBookingScreen(
                                            subService: sub,
                                          ),
                                        ),
                                      );
                                    },
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: TestColors.navy,
                                      foregroundColor: Colors.white,
                                      elevation: 0,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                    ),
                                    child: const Text(
                                      'Book Now',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
