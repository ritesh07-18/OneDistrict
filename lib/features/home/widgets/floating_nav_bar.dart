import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// One destination of the [FloatingNavBar].
class FloatingNavItem {
  const FloatingNavItem({
    required this.icon,
    required this.label,
    this.activeIcon,
  });

  /// Icon shown when the destination is not selected.
  final IconData icon;

  /// Icon shown when the destination is selected. Falls back to [icon].
  final IconData? activeIcon;

  /// Localised label rendered under the icon.
  final String label;
}

/// A detached, rounded bottom navigation bar that floats above the baseline
/// instead of being welded to it.
///
/// Behaviour:
///  * the whole bar is inset from the screen edges and lifted off the bottom
///    by its own margin, so content behind it stays visible;
///  * every icon pops in on a staggered elastic curve the first time the bar
///    appears, one after another;
///  * the selected destination pops again every time it becomes active, so
///    tapping a tab gives the icon a physical bounce.
class FloatingNavBar extends StatefulWidget {
  const FloatingNavBar({
    super.key,
    required this.items,
    required this.currentIndex,
    required this.onSelected,
    this.selectedColor = const Color(0xFF2563EB),
    this.unselectedColor,
    this.margin = const EdgeInsets.fromLTRB(16, 0, 16, 12),
  });

  final List<FloatingNavItem> items;
  final int currentIndex;
  final ValueChanged<int> onSelected;
  final Color selectedColor;

  /// Defaults to `colorScheme.onSurfaceVariant` when omitted.
  final Color? unselectedColor;

  /// Space between the bar and the bottom of the screen.
  final EdgeInsets margin;

  @override
  State<FloatingNavBar> createState() => _FloatingNavBarState();
}

class _FloatingNavBarState extends State<FloatingNavBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _entrance = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 760),
  );

  /// Per-item elastic scale for the staggered pop-in.
  late final List<Animation<double>> _itemEntrances = List.generate(
    widget.items.length,
    (index) {
      final count = widget.items.length == 1 ? 1 : widget.items.length - 1;
      final start = index * (0.55 / count);
      return CurvedAnimation(
        parent: _entrance,
        curve: Interval(start, (start + 0.45).clamp(0.0, 1.0),
            curve: Curves.easeOutBack),
      );
    },
  );

  late final Animation<double> _barEntrance = CurvedAnimation(
    parent: _entrance,
    curve: const Interval(0.0, 0.6, curve: Curves.easeOutCubic),
  );

  @override
  void initState() {
    super.initState();
    _entrance.forward();
  }

  @override
  void dispose() {
    _entrance.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final unselected = widget.unselectedColor ?? scheme.onSurfaceVariant;
    final isDark = scheme.brightness == Brightness.dark;

    return SafeArea(
      top: false,
      child: Padding(
        padding: widget.margin,
        child: FadeTransition(
          opacity: _barEntrance,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.35),
              end: Offset.zero,
            ).animate(_barEntrance),
            child: Container(
              height: 66,
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
              decoration: BoxDecoration(
                color: isDark
                    ? Color.alphaBlend(
                        Colors.white.withValues(alpha: 0.06), scheme.surface)
                    : scheme.surface,
                borderRadius: BorderRadius.circular(34),
                border: Border.all(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.08)
                      : Colors.black.withValues(alpha: 0.04),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.16),
                    blurRadius: 24,
                    spreadRadius: -4,
                    offset: const Offset(0, 8),
                  ),
                  BoxShadow(
                    color: widget.selectedColor.withValues(alpha: 0.14),
                    blurRadius: 18,
                    spreadRadius: -6,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                children: [
                  for (var i = 0; i < widget.items.length; i++)
                    Expanded(
                      child: _FloatingNavButton(
                        item: widget.items[i],
                        selected: widget.currentIndex == i,
                        selectedColor: widget.selectedColor,
                        unselectedColor: unselected,
                        entrance: _itemEntrances[i],
                        onTap: () {
                          HapticFeedback.selectionClick();
                          widget.onSelected(i);
                        },
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FloatingNavButton extends StatelessWidget {
  const _FloatingNavButton({
    required this.item,
    required this.selected,
    required this.selectedColor,
    required this.unselectedColor,
    required this.entrance,
    required this.onTap,
  });

  final FloatingNavItem item;
  final bool selected;
  final Color selectedColor;
  final Color unselectedColor;
  final Animation<double> entrance;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? selectedColor : unselectedColor;

    return Semantics(
      button: true,
      selected: selected,
      label: item.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ScaleTransition(
          scale: entrance,
          child: Center(
            child: AnimatedScale(
              // The "pop": the active icon grows and lifts out of the bar.
              scale: selected ? 1.18 : 1.0,
              duration: const Duration(milliseconds: 420),
              curve: Curves.easeOutBack,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 320),
                    curve: Curves.easeOutCubic,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 4),
                    decoration: BoxDecoration(
                      color: selected
                          ? selectedColor.withValues(alpha: 0.14)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Icon(
                      selected ? (item.activeIcon ?? item.icon) : item.icon,
                      size: 23,
                      color: color,
                    ),
                  ),
                  const SizedBox(height: 1),
                  AnimatedDefaultTextStyle(
                    duration: const Duration(milliseconds: 260),
                    style: TextStyle(
                      fontSize: 10,
                      height: 1.1,
                      fontWeight:
                          selected ? FontWeight.w700 : FontWeight.w500,
                      color: color.withValues(
                          alpha: selected ? 1.0 : 0.72),
                    ),
                    child: Text(
                      item.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}