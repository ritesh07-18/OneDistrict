import 'package:flutter/material.dart';
import 'package:onedistrict/features/test_home/data/test_home_mock_data.dart';
import 'package:onedistrict/features/test_home/theme/test_home_theme.dart';

class TestTrustQualitySection extends StatelessWidget {
  const TestTrustQualitySection({super.key});

  @override
  Widget build(BuildContext context) {
    final trustItems = TestHomeMockData.trustItems;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: TestColors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: TestColors.navy.withValues(alpha: 0.15), width: 1),
        boxShadow: TestDecorations.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: TestColors.navy.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.shield_rounded,
                    color: TestColors.navy, size: 20),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'OneDistrict Trust & Quality',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: TestColors.black,
                      ),
                    ),
                    Text(
                      'Safe, guaranteed & professional doorstep home services',
                      style: TextStyle(fontSize: 11, color: TestColors.textMuted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Divider(height: 1, color: TestColors.divider),
          const SizedBox(height: 16),

          // Flexible Column Layout to prevent height overflow
          Column(
            children: trustItems.map((item) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: TestColors.navy,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(item.icon, color: Colors.white, size: 18),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.title,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: TestColors.black,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            item.subtitle,
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: TestColors.textMuted,
                              height: 1.25,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}
