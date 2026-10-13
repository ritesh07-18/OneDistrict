import 'package:flutter/material.dart';

/// Paints the app-wide background: a clearly-blue royal/navy tint fading
/// through white, with a couple of very soft royal-blue glows for depth.
///
/// The app has no dark mode, so this is the same on every screen.
class AppBackground extends StatelessWidget {
  final Widget child;
  const AppBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFFB7CDFB), // light royal blue
            Color(0xFFDCE7FD),
            Color(0xFFFFFFFF), // white
            Color(0xFFC7D9FB), // royal blue again
          ],
          stops: [0.0, 0.38, 0.68, 1.0],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          const _SoftGlow(
            alignment: Alignment.topRight,
            size: 520,
            color: Color(0xFF1E3A8A), // navy
            opacity: 0.10,
          ),
          const _SoftGlow(
            alignment: Alignment.bottomLeft,
            size: 560,
            color: Color(0xFF2563EB), // royal blue
            opacity: 0.10,
          ),
          const _WatermarkPattern(),
          child,
        ],
      ),
    );
  }
}

/// A large, faint circular glow used to give the flat gradient some depth.
class _SoftGlow extends StatelessWidget {
  final Alignment alignment;
  final double size;
  final Color color;
  final double opacity;

  const _SoftGlow({
    required this.alignment,
    required this.size,
    required this.color,
    required this.opacity,
  });

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Align(
        alignment: alignment,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              colors: [
                color.withValues(alpha: opacity),
                color.withValues(alpha: 0),
              ],
              stops: const [0.0, 1.0],
            ),
          ),
        ),
      ),
    );
  }
}

class _WatermarkPattern extends StatelessWidget {
  const _WatermarkPattern();

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Stack(
        children: [
          for (final wm in _watermarks)
            _WmIcon(
              wm.icon,
              size: wm.size,
              left: wm.left,
              right: wm.right,
              top: wm.top,
              bottom: wm.bottom,
              rotation: wm.rotation,
            ),
        ],
      ),
    );
  }
}

const _watermarks = [
  _WmSpec(Icons.home_work, size: 150, left: -30, top: 30, rotation: -0.35),
  _WmSpec(Icons.directions_car, size: 150, right: -30, top: 30, rotation: 0.35),
  _WmSpec(Icons.storefront, size: 140, right: -20, top: 260, rotation: 0.30),
  _WmSpec(Icons.restaurant, size: 140, left: -20, top: 300, rotation: -0.30),
  _WmSpec(Icons.local_hospital, size: 130, right: -10, top: 520, rotation: 0.28),
  _WmSpec(Icons.shopping_bag, size: 130, left: -10, top: 560, rotation: -0.28),
  _WmSpec(Icons.directions_bus, size: 140, left: -25, bottom: 220, rotation: 0.30),
  _WmSpec(Icons.school, size: 140, right: -25, bottom: 200, rotation: -0.30),
  _WmSpec(Icons.hotel, size: 130, left: -10, bottom: 30, rotation: 0.25),
  _WmSpec(Icons.local_grocery_store, size: 130, right: -10, bottom: 30, rotation: -0.25),
];

class _WmSpec {
  final IconData icon;
  final double size;
  final double? left;
  final double? right;
  final double? top;
  final double? bottom;
  final double rotation;

  const _WmSpec(
    this.icon, {
    required this.size,
    this.left,
    this.right,
    this.top,
    this.bottom,
    this.rotation = 0,
  });
}

class _WmIcon extends StatelessWidget {
  final IconData icon;
  final double size;
  final double? left;
  final double? right;
  final double? top;
  final double? bottom;
  final double rotation;

  const _WmIcon(
    this.icon, {
    required this.size,
    this.left,
    this.right,
    this.top,
    this.bottom,
    this.rotation = 0,
  });

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: left,
      right: right,
      top: top,
      bottom: bottom,
      child: Transform.rotate(
        angle: rotation,
        child: Opacity(
          opacity: 0.07,
          child: Icon(icon, size: size, color: const Color(0xFF2563EB)),
        ),
      ),
    );
  }
}
