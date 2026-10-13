import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:onedistrict/core/theme/app_colors.dart';

/// The OneDistrict "shopping bag" loader.
///
/// A brand-coloured bag silhouette carrying the OneDistrict logo that gently
/// bounces. It is the delivery / shopping loading state — grocery, checkout,
/// placing a delivery order, order details and delivery tracking — so those
/// flows feel on-brand instead of showing a generic spinner.
///
/// The animation is skipped when the platform requests reduced motion
/// ([MediaQuery.disableAnimationsOf]) and the widget is a plain [Column] so it
/// can be dropped into a `Center`, a `SliverFillRemaining` or a card.
class OneDistrictBagLoader extends StatefulWidget {
  const OneDistrictBagLoader({
    super.key,
    this.size = 72,
    this.message,
    this.color = AppColors.primary,
    this.useLogo = true,
  });

  /// Height of the bag body. The widget is a little taller to leave room for
  /// the bounce.
  final double size;

  /// Optional caption shown under the bag (e.g. "Placing your order…").
  final String? message;

  /// Brand colour the bag is tinted with.
  final Color color;

  /// When true the OneDistrict logo is placed on the bag; otherwise a generic
  /// storefront glyph is used (helpful in tests without the asset bundle).
  final bool useLogo;

  @override
  State<OneDistrictBagLoader> createState() => _OneDistrictBagLoaderState();
}

class _OneDistrictBagLoaderState extends State<OneDistrictBagLoader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  );

  @override
  void initState() {
    super.initState();
    _controller.repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    if (reduceMotion) {
      if (_controller.isAnimating) _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: widget.size,
          height: widget.size * 1.18,
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, child) {
              final t = _controller.value;
              // Smooth 0→1→0 lift: the bag rises and falls once per cycle.
              final lift = reduceMotion ? 0.0 : 0.5 - 0.5 * math.cos(2 * math.pi * t);
              final dy = -widget.size * 0.16 * lift;
              // Squash a touch at the bottom of the bounce, stretch at the top.
              final sx = 1 + 0.04 * (1 - lift);
              final sy = 1 - 0.05 * (1 - lift);
              return Transform.translate(
                offset: Offset(0, dy),
                child: Transform.scale(
                  scaleX: sx,
                  scaleY: sy,
                  child: child,
                ),
              );
            },
            child: _Bag(size: widget.size, color: widget.color, useLogo: widget.useLogo),
          ),
        ),
        if (widget.message != null) ...[
          const SizedBox(height: 14),
          Text(
            widget.message!,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ],
    );
  }
}

class _Bag extends StatelessWidget {
  const _Bag({required this.size, required this.color, required this.useLogo});

  final double size;
  final Color color;
  final bool useLogo;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Stack(
      alignment: Alignment.center,
      children: [
        ShaderMask(
          blendMode: BlendMode.srcIn,
          shaderCallback: (bounds) => LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [color, Color.lerp(color, Colors.white, 0.35) ?? color],
          ).createShader(bounds),
          child: Icon(Icons.shopping_bag_rounded, size: size, color: Colors.white),
        ),
        if (useLogo)
          Positioned(
            bottom: size * 0.12,
            child: Container(
              width: size * 0.44,
              height: size * 0.44,
              padding: EdgeInsets.all(size * 0.05),
              decoration: BoxDecoration(
                color: scheme.surface,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.18),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              clipBehavior: Clip.antiAlias,
              child: Image.asset(
                'assets/images/logo.png',
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => Icon(
                  Icons.storefront_rounded,
                  size: size * 0.26,
                  color: color,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Convenience wrapper that centres [OneDistrictBagLoader] on a transparent
/// surface. Useful as a full-screen loading body.
class OneDistrictBagLoaderScreen extends StatelessWidget {
  const OneDistrictBagLoaderScreen({super.key, this.message, this.size = 72});

  final String? message;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: OneDistrictBagLoader(size: size, message: message),
    );
  }
}
