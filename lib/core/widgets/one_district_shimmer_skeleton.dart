import 'package:flutter/material.dart';
import 'package:onedistrict/core/widgets/responsive_content.dart';

/// Shimmer skeleton loader for content surfaces.
///
/// Wraps a layout of [SkeletonBox]es with a soft, moving highlight so the
/// placeholder reads as "loading" instead of a hard block. Layouts are built
/// to match the real content (home banner/carousel/categories, listing tiles,
/// product grids, reviews, generic lists) so there is no jump when real data
/// arrives.
///
/// The shimmer is skipped when the platform requests reduced motion.
///
/// ```dart
/// body: loading
///     ? OneDistrictShimmerSkeleton.listingList()
///     : ListView(...),
/// ```
class OneDistrictShimmerSkeleton extends StatefulWidget {
  const OneDistrictShimmerSkeleton({super.key, required this.child});

  /// The skeleton layout to animate (composed of [SkeletonBox]es).
  final Widget child;

  /// A vertical list of listing tiles matching `ListingTileCard`.
  static Widget listingList({int count = 6, EdgeInsetsGeometry? padding}) =>
      OneDistrictShimmerSkeleton(
        child: _ListingListSkeleton(count: count, padding: padding),
      );

  /// A product grid matching the grocery product surfaces.
  static Widget productGrid({int count = 6}) =>
      OneDistrictShimmerSkeleton(child: _ProductGridSkeleton(count: count));

  /// A home-page skeleton: banner, featured carousel and category grid.
  static Widget home() =>
      const OneDistrictShimmerSkeleton(child: _HomeSkeleton());

  /// The horizontal featured carousel used on the Home tab.
  static Widget featuredRow({int count = 2, double height = 330}) =>
      OneDistrictShimmerSkeleton(
        child: _FeaturedRowSkeleton(count: count, height: height),
      );

  /// A single content banner matching an `AspectRatio(16 / 9)` slot.
  static Widget banner() => const OneDistrictShimmerSkeleton(
        child: SkeletonBox(radius: 20),
      );

  /// A list of review rows.
  static Widget reviews({int count = 3}) =>
      OneDistrictShimmerSkeleton(child: _ReviewsSkeleton(count: count));

  /// A generic list of rounded rows.
  static Widget list({int count = 5, double itemHeight = 72}) =>
      OneDistrictShimmerSkeleton(
        child: _ListSkeleton(count: count, itemHeight: itemHeight),
      );

  @override
  State<OneDistrictShimmerSkeleton> createState() =>
      _OneDistrictShimmerSkeletonState();
}

class _OneDistrictShimmerSkeletonState extends State<OneDistrictShimmerSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1300),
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
      return widget.child;
    }
    if (!_controller.isAnimating) _controller.repeat();

    final dark = Theme.of(context).brightness == Brightness.dark;
    final base = SkeletonBox.baseColor(dark);
    final highlight = SkeletonBox.highlightColor(dark);

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) => ShaderMask(
        blendMode: BlendMode.srcATop,
        shaderCallback: (bounds) => LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [base, highlight, base],
          stops: const [0.1, 0.3, 0.4],
          transform: _SlidingGradientTransform(
            slidePercent: _controller.value * 2 - 1,
          ),
        ).createShader(bounds),
        child: child,
      ),
      child: widget.child,
    );
  }
}

/// Slides the shimmer gradient horizontally across its bounds.
class _SlidingGradientTransform extends GradientTransform {
  const _SlidingGradientTransform({required this.slidePercent});

  final double slidePercent;

  @override
  Matrix4? transform(Rect bounds, {TextDirection? textDirection}) =>
      Matrix4.translationValues(bounds.width * slidePercent, 0, 0);
}

/// A single opaque placeholder block. Colour follows the theme (readable on
/// both light and dark backgrounds).
class SkeletonBox extends StatelessWidget {
  const SkeletonBox({
    super.key,
    this.width,
    this.height,
    this.radius = 8,
    this.circle = false,
    this.margin,
  });

  final double? width;
  final double? height;
  final double radius;
  final bool circle;
  final EdgeInsetsGeometry? margin;

  static Color baseColor(bool dark) =>
      dark ? const Color(0xFF1E2A38) : const Color(0xFFE6EDF6);

  static Color highlightColor(bool dark) =>
      dark ? const Color(0xFF2C3D50) : const Color(0xFFF6FAFF);

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: width,
      height: height,
      margin: margin,
      decoration: BoxDecoration(
        color: baseColor(dark),
        shape: circle ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: circle ? null : BorderRadius.circular(radius),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Composed skeletons
// ---------------------------------------------------------------------------

class _ListingListSkeleton extends StatelessWidget {
  const _ListingListSkeleton({required this.count, this.padding});

  final int count;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final height =
        MediaQuery.sizeOf(context).width >= ResponsiveLayout.desktopWidth
            ? 168.0
            : 134.0;
    return ListView(
      padding: padding ?? const EdgeInsets.symmetric(vertical: 8),
      children: [
        for (var i = 0; i < count; i++) _ListingTileSkeleton(height: height),
      ],
    );
  }
}

class _ListingTileSkeleton extends StatelessWidget {
  const _ListingTileSkeleton({required this.height});

  final double height;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      child: SizedBox(
        height: height,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: const [
            Expanded(
              flex: 3,
              child: SkeletonBox(radius: 14),
            ),
            SizedBox(width: 12),
            Expanded(
              flex: 7,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  SkeletonBox(height: 16, width: double.infinity),
                  SkeletonBox(height: 12, width: 130),
                  SkeletonBox(height: 18, width: 84),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProductGridSkeleton extends StatelessWidget {
  const _ProductGridSkeleton({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final columns = width >= 900 ? 4 : (width >= 600 ? 3 : 2);
    return GridView.builder(
      padding: const EdgeInsets.all(14),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: columns,
        crossAxisSpacing: 14,
        mainAxisSpacing: 14,
        childAspectRatio: 0.72,
      ),
      itemCount: count,
      itemBuilder: (context, _) => const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: SkeletonBox(radius: 14)),
          SizedBox(height: 10),
          SkeletonBox(height: 13, width: double.infinity),
          SizedBox(height: 7),
          SkeletonBox(height: 12, width: 90),
          SizedBox(height: 9),
          SkeletonBox(height: 16, width: 60),
        ],
      ),
    );
  }
}

class _HomeSkeleton extends StatelessWidget {
  const _HomeSkeleton();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const AspectRatio(aspectRatio: 16 / 9, child: SkeletonBox(radius: 20)),
        const SizedBox(height: 20),
        const SkeletonBox(height: 20, width: 120, radius: 6),
        const SizedBox(height: 16),
        SizedBox(
          height: 330,
          child: ListView(
            scrollDirection: Axis.horizontal,
            physics: const NeverScrollableScrollPhysics(),
            children: const [
              SizedBox(width: 260, child: _FeaturedCardSkeleton()),
              SizedBox(width: 12),
              SizedBox(width: 260, child: _FeaturedCardSkeleton()),
            ],
          ),
        ),
        const SizedBox(height: 24),
        const SkeletonBox(height: 20, width: 120, radius: 6),
        const SizedBox(height: 14),
        GridView.count(
          crossAxisCount: 4,
          crossAxisSpacing: 10,
          mainAxisSpacing: 10,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          childAspectRatio: 0.92,
          children: [
            for (var i = 0; i < 8; i++)
              const Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SkeletonBox(width: 50, height: 50, circle: true),
                  SizedBox(height: 8),
                  SkeletonBox(height: 10, width: 42, radius: 5),
                ],
              ),
          ],
        ),
      ],
    );
  }
}

class _FeaturedCardSkeleton extends StatelessWidget {
  const _FeaturedCardSkeleton();

  @override
  Widget build(BuildContext context) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SkeletonBox(height: 150, radius: 16),
        SizedBox(height: 12),
        SkeletonBox(height: 16, width: double.infinity),
        SizedBox(height: 10),
        SkeletonBox(height: 13, width: 140),
        SizedBox(height: 8),
        SkeletonBox(height: 16, width: 90),
      ],
    );
  }
}

class _FeaturedRowSkeleton extends StatelessWidget {
  const _FeaturedRowSkeleton({required this.count, required this.height});

  final int count;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: ListView(
        scrollDirection: Axis.horizontal,
        physics: const NeverScrollableScrollPhysics(),
        children: [
          for (var i = 0; i < count; i++) ...[
            if (i > 0) const SizedBox(width: 12),
            const SizedBox(width: 260, child: _FeaturedCardSkeleton()),
          ],
        ],
      ),
    );
  }
}

class _ReviewsSkeleton extends StatelessWidget {
  const _ReviewsSkeleton({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < count; i++)
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SkeletonBox(width: 36, height: 36, circle: true),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SkeletonBox(height: 13, width: 120),
                      SizedBox(height: 8),
                      SkeletonBox(height: 12, width: double.infinity),
                      SizedBox(height: 8),
                      SkeletonBox(height: 12, width: 200),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _ListSkeleton extends StatelessWidget {
  const _ListSkeleton({required this.count, required this.itemHeight});

  final int count;
  final double itemHeight;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < count; i++)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: SkeletonBox(height: itemHeight, radius: 12),
          ),
      ],
    );
  }
}
