import 'package:flutter/material.dart';

class AppBackground extends StatelessWidget {
  final Widget child;
  const AppBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: dark
              ? [
                  const Color(0xFF000000),
                  const Color(0xFF000000),
                  const Color(0xFF000000),
                ]
              : [
                  const Color(0xFFEAF3FF),
                  const Color(0xFFF8FCFF),
                  const Color(0xFFF1F8FF),
                ],
          stops: const [0.0, 0.55, 1.0],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          _WatermarkPattern(dark: dark),
          child,
        ],
      ),
    );
  }
}

class _WatermarkPattern extends StatelessWidget {
  final bool dark;
  const _WatermarkPattern({required this.dark});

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
              color: dark ? Colors.white : const Color(0xFF2563EB),
            ),
        ],
      ),
    );
  }
}

const _watermarks = [
  _WmSpec(Icons.home_work, size: 150, left: -30, top: 30, rotation: -0.35),
  _WmSpec(Icons.directions_car, size: 130, right: -25, top: 130, rotation: 0.2),
  _WmSpec(Icons.business, size: 140, left: -20, top: 280, rotation: 0.15),
  _WmSpec(Icons.electric_bolt, size: 120, right: 30, top: 330, rotation: -0.15),
  _WmSpec(Icons.restaurant, size: 130, left: 40, top: 460, rotation: 0.25),
  _WmSpec(Icons.plumbing, size: 120, right: -15, top: 520, rotation: -0.3),
  _WmSpec(Icons.diamond, size: 130, left: -30, top: 620, rotation: 0.35),
  _WmSpec(Icons.shopping_cart, size: 120, right: 25, top: 680, rotation: -0.2),
  _WmSpec(Icons.handyman, size: 140, left: 10, bottom: 40, rotation: 0.2),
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
    this.size = 120,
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
  final Color color;

  const _WmIcon(
    this.icon, {
    this.size = 120,
    this.left,
    this.right,
    this.top,
    this.bottom,
    this.rotation = 0,
    required this.color,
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
          opacity: 0.06,
          child: Icon(icon, size: size, color: color),
        ),
      ),
    );
  }
}
