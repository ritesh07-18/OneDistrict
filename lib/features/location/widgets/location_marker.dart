import 'package:flutter/material.dart';

/// A map pin rendered at a picked coordinate.
///
/// Deliberately a circle rather than a teardrop: a circle is centred on its
/// coordinate, so [Marker]'s default `Alignment.center` places it exactly on
/// the point with no offset maths.
class LocationMarker extends StatelessWidget {
  const LocationMarker({super.key, this.color = const Color(0xFF2563EB)});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 3),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.3),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
    );
  }
}
