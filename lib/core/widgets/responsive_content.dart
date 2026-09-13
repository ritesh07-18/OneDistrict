import 'package:flutter/material.dart';

/// Shared layout breakpoint. Wide screens (web desktop / large tablets) get
/// the desktop-adapted layouts; narrower screens keep the exact mobile app UI.
class ResponsiveLayout {
  static const double desktopWidth = 900;
}

/// Centers [child] with at most [maxWidth] on wide screens. On phones the
/// available width is always below [maxWidth], so this is a no-op and the
/// layout looks exactly like the mobile app.
class ResponsiveContent extends StatelessWidget {
  final Widget child;
  final double maxWidth;

  const ResponsiveContent({super.key, required this.child, this.maxWidth = 1200});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );
  }
}