import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:onedistrict/core/theme/app_colors.dart';

/// Three smoothly animated brand-coloured dots.
///
/// Used for short-running actions — Place Order, Save Listing, Upload Image,
/// Submit, Post Review, Send Report, Save Changes — where a full-screen loader
/// would be too heavy. Each dot rises and fades in a staggered wave.
///
/// The animation is skipped when the platform requests reduced motion.
class OneDistrictThreeDotLoader extends StatefulWidget {
  const OneDistrictThreeDotLoader({
    super.key,
    this.dotSize = 7,
    this.spacing = 5,
    this.dotCount = 3,
    this.color = AppColors.primary,
    this.duration = const Duration(milliseconds: 900),
  });

  final double dotSize;
  final double spacing;
  final int dotCount;
  final Color color;
  final Duration duration;

  @override
  State<OneDistrictThreeDotLoader> createState() =>
      _OneDistrictThreeDotLoaderState();
}

class _OneDistrictThreeDotLoaderState extends State<OneDistrictThreeDotLoader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.duration,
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
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (var i = 0; i < widget.dotCount; i++) ...[
          if (i > 0) SizedBox(width: widget.spacing),
          _Dot(
            controller: _controller,
            index: i,
            count: widget.dotCount,
            size: widget.dotSize,
            color: widget.color,
            animate: !reduceMotion,
          ),
        ],
      ],
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({
    required this.controller,
    required this.index,
    required this.count,
    required this.size,
    required this.color,
    required this.animate,
  });

  final AnimationController controller;
  final int index;
  final int count;
  final double size;
  final Color color;
  final bool animate;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        // Each dot lags the previous one by 1/count of the cycle.
        final phase = animate
            ? (controller.value + index / count) % 1.0
            : 0.5;
        // 0..1..0 wave; peaks when the dot is "up".
        final wave = 0.5 - 0.5 * math.cos(2 * math.pi * phase);
        final opacity = 0.35 + 0.65 * wave;
        final lift = size * 0.9 * wave;
        return Transform.translate(
          offset: Offset(0, -lift),
          child: Opacity(
            opacity: opacity,
            child: Container(
              width: size,
              height: size,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
          ),
        );
      },
    );
  }
}

/// A button child that swaps [child] (usually the button's label) for a
/// [OneDistrictThreeDotLoader] while [loading] is true.
///
/// Use it together with `onPressed: loading ? null : _handler` so duplicate
/// submissions are blocked and the original label returns once the request
/// finishes. Colours default to the current button foreground via
/// `IconTheme`/`DefaultTextStyle`, so most call sites only pass [child].
class OneDistrictButtonLoader extends StatelessWidget {
  const OneDistrictButtonLoader({
    super.key,
    required this.loading,
    required this.child,
    this.color,
    this.dotSize = 6,
  });

  final bool loading;
  final Widget child;
  final Color? color;
  final double dotSize;

  @override
  Widget build(BuildContext context) {
    if (!loading) return child;
    final resolved =
        color ?? DefaultTextStyle.of(context).style.color ?? Colors.white;
    return OneDistrictThreeDotLoader(color: resolved, dotSize: dotSize);
  }
}
