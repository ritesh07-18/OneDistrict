import 'package:flutter/material.dart';

class RatingBadge extends StatelessWidget {
  final dynamic listing;
  final double? size;
  final Color? color;

  const RatingBadge({super.key, required this.listing, this.size, this.color});

  @override
  Widget build(BuildContext context) {
    final count = (listing?['rating_count'] as num?)?.toInt() ?? 0;
    final avgRaw = listing?['avg_rating'];
    final avg = avgRaw is num ? avgRaw.toDouble() : 0.0;
    if (count == 0 || avg <= 0) return const SizedBox.shrink();

    final iconSize = size ?? 14;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.star, size: iconSize, color: const Color(0xFFD4A017)),
        const SizedBox(width: 3),
        Text(
          '${avg.toStringAsFixed(1)} \u2729 ($count)',
          style: TextStyle(
            fontSize: (size ?? 14) * 0.95,
            fontWeight: FontWeight.w600,
            color: color ?? const Color(0xFFB8860B),
          ),
        ),
      ],
    );
  }
}
