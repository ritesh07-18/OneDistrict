import 'package:flutter/material.dart';

/// Static placeholder used while network images load. Unlike a spinning
/// [CircularProgressIndicator] it never animates, so long lists of images
/// can load without hammering the rasterizer on every frame.
class ImagePlaceholder extends StatelessWidget {
  const ImagePlaceholder({super.key, this.icon = Icons.image});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return ColoredBox(
      color: dark ? const Color(0xFF1E2A38) : const Color(0xFFEEF2F7),
      child: Center(
        child: Icon(
          icon,
          color: dark ? Colors.grey.shade600 : Colors.grey.shade400,
        ),
      ),
    );
  }
}
