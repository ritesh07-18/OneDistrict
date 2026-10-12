import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:onedistrict/core/theme/app_colors.dart';
import 'package:onedistrict/l10n/language_provider.dart';

/// The one place a grocery price is drawn.
///
/// Takes plain numbers rather than a model, because the surfaces that show a
/// price do not all have a model to show. A catalogue tile has a whole
/// GroceryProduct, but an order line only has the unit price frozen at
/// purchase time and no MRP on file at all. Keeping the contract primitive lets
/// both share this widget, and keeps an order line on the same single-price
/// rendering instead of growing a second, subtly different price string.
///
/// A product has two numbers: the MRP it is printed at and the lower price the
/// store actually charges. When the MRP is genuinely above the price the block
/// reads
///
///     ~~₹220~~   ₹199   10% off
///
/// with the MRP struck through. Otherwise it collapses to a single
/// `₹199 /500GM` line, so an item sold at its MRP never shows a strike on a
/// number that is not actually a saving. An order line, which has no MRP, takes
/// that second path by default.
///
/// [hasDiscount] owns that decision, so every surface agrees.
class GroceryPrice extends StatelessWidget {
  /// What the customer pays.
  final double price;

  /// The printed MRP, or 0 when there is none on file. Display only -- it is
  /// never used in a total. Order lines have no MRP column, so they leave this
  /// at 0 and render as a plain single price.
  final double mrp;

  /// Pack size, shown as a `/500GM` suffix when [showUnit] is set.
  final String unit;

  /// Font size of the selling price. The struck MRP is derived from it
  /// (roughly two thirds) so a caller only has to size the number it cares
  /// about.
  final double priceSize;

  /// Font weight of the selling price.
  final FontWeight priceWeight;

  /// Colour of the selling price. Defaults to the brand blue already used for
  /// prices across the grocery screens.
  final Color? priceColor;

  /// Whether to append the pack size as `/500GM`. Off for the dense product
  /// grid, where the unit already has its own line.
  final bool showUnit;

  /// Whether to append the green `10% off` pill. Needs the horizontal room, so
  /// it is off in the product grid.
  final bool showPercent;

  const GroceryPrice({
    super.key,
    required this.price,
    this.mrp = 0,
    this.unit = '',
    this.priceSize = 13,
    this.priceWeight = FontWeight.bold,
    this.priceColor,
    this.showUnit = false,
    this.showPercent = false,
  });

  /// True when the MRP genuinely sits above the price, so there is a real
  /// saving to advertise. Deliberately strict: a sheet typo where the "MRP"
  /// came out lower than the price must not render a struck number that is
  /// smaller than the price beside it.
  bool get hasDiscount => mrp > price;

  /// Whole-percent saving off the MRP, or 0 when there is no discount.
  int get discountPercent =>
      hasDiscount ? (((mrp - price) / mrp) * 100).round() : 0;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final on = priceColor ?? AppColors.primary;
    final off = scheme.onSurfaceVariant;
    final priceText = price.toStringAsFixed(0);
    final unitSuffix = showUnit && unit.isNotEmpty ? '/$unit' : '';

    final children = <Widget>[];

    if (hasDiscount) {
      // Flexible, and first in the row, so that on a narrow tile the struck
      // MRP is what gives way -- the selling price has to stay legible.
      children.add(
        Flexible(
          child: Text(
            '₹${mrp.toStringAsFixed(0)}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: priceSize * 0.78,
              fontWeight: FontWeight.w500,
              color: off,
              decoration: TextDecoration.lineThrough,
              decorationColor: off,
            ),
          ),
        ),
      );
      children.add(const SizedBox(width: 6));
    }

    children.add(
      Text(
        '₹$priceText$unitSuffix',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: priceSize, fontWeight: priceWeight, color: on),
      ),
    );

    if (showPercent && hasDiscount) {
      children.add(const SizedBox(width: 6));
      children.add(_PercentPill(percent: discountPercent));
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: children,
    );
  }
}

/// Green "N% off" pill. Sized off the surrounding price text so it reads as a
/// label rather than a second price.
class _PercentPill extends StatelessWidget {
  final int percent;

  const _PercentPill({required this.percent});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      decoration: BoxDecoration(
        color: AppColors.discount.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        Provider.of<LanguageProvider>(context)
            .trWith('od_percent_off', {'percent': '$percent'}),
        maxLines: 1,
        style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: AppColors.discount),
      ),
    );
  }
}
