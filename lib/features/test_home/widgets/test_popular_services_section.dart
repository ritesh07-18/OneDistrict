import 'package:flutter/material.dart';
import 'package:onedistrict/features/test_home/data/test_home_mock_data.dart';
import 'package:onedistrict/features/test_home/models/test_service_models.dart';
import 'package:onedistrict/features/test_home/theme/test_home_theme.dart';
import 'package:onedistrict/features/test_home/widgets/test_service_booking_sheet.dart';

class TestPopularServicesSection extends StatelessWidget {
  final ValueChanged<TestPopularService>? onServiceTap;

  const TestPopularServicesSection({super.key, this.onServiceTap});

  @override
  Widget build(BuildContext context) {
    final services = TestHomeMockData.popularServices;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 20),
          child: Text('Popular Services', style: TestTypography.sectionTitle),
        ),
        const SizedBox(height: 14),
        SizedBox(
          height: 245,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            itemCount: services.length,
            itemBuilder: (context, index) {
              final service = services[index];
              return Container(
                width: 175,
                margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                decoration: BoxDecoration(
                  color: TestColors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: TestColors.cardBorder, width: 1),
                  boxShadow: TestDecorations.cardShadow,
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Image Thumbnail
                      SizedBox(
                        height: 105,
                        width: double.infinity,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            Image.network(
                              service.imageUrl,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, _) => Container(
                                color: TestColors.navy.withValues(alpha: 0.1),
                                child: const Icon(Icons.build_rounded,
                                    color: TestColors.navy),
                              ),
                            ),

                            // Rating Chip (Navy Blue / White)
                            Positioned(
                              top: 8,
                              left: 8,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 6, vertical: 3),
                                decoration: BoxDecoration(
                                  color: TestColors.black.withValues(alpha: 0.8),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.star_rounded,
                                        color: Colors.amber, size: 12),
                                    const SizedBox(width: 3),
                                    Text(
                                      '${service.rating}',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 10,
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

                      // Details
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.all(10.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    service.name,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w800,
                                      color: TestColors.black,
                                      height: 1.2,
                                    ),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${service.duration} • (${service.ratingCount}+ reviews)',
                                    style: const TextStyle(
                                      fontSize: 10,
                                      color: TestColors.textMuted,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'Starts at',
                                        style: TextStyle(
                                          fontSize: 9,
                                          color: TestColors.textMuted,
                                        ),
                                      ),
                                      Text(
                                        '₹${service.startingPrice.toStringAsFixed(0)}',
                                        style: const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w900,
                                          color: TestColors.navy,
                                        ),
                                      ),
                                    ],
                                  ),
                                  SizedBox(
                                    height: 30,
                                    child: ElevatedButton(
                                      onPressed: () {
                                        if (onServiceTap != null) {
                                          onServiceTap!(service);
                                        } else {
                                          TestServiceBookingSheet.show(
                                            context,
                                            serviceName: service.name,
                                            categoryName: service.categoryName,
                                            startingPrice: service.startingPrice,
                                          );
                                        }
                                      },
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: TestColors.navy,
                                        foregroundColor: TestColors.white,
                                        elevation: 0,
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 12),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                      ),
                                      child: const Text(
                                        '+ Add',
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
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
