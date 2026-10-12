import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:onedistrict/l10n/language_provider.dart';
import 'package:onedistrict/core/theme/app_colors.dart';
import 'package:onedistrict/core/widgets/golden_strip.dart';
import 'package:onedistrict/core/widgets/listing_image_view.dart';
import 'package:onedistrict/core/widgets/rating_badge.dart';
import 'package:onedistrict/core/widgets/responsive_content.dart';

/// The single listing tile used by every listing surface in the app.
///
/// The listing photo fills the **left 30%** of the tile and the title, rating,
/// location and price fill the remaining **70%**. Nothing is stacked under the
/// image any more, so a listing reads as one row of information instead of a
/// tall image with a caption.
///
/// Sizing is responsive: phones get a short, dense tile while laptops/desktop
/// get a taller tile with room for larger type and the extra `type` line. Use
/// [heightFor] to size parent widgets (grids, carousels) to match.
class ListingTileCard extends StatelessWidget {
  const ListingTileCard({
    super.key,
    required this.listing,
    required this.onTap,
    this.footer,
    this.statusChip,
    this.imageFlex = 3,
    this.height,
    this.color,
    this.margin = const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
  });

  /// Row from the `listings` table (an untyped Supabase map).
  final dynamic listing;

  /// Required so `core/widgets` never has to import a feature screen; callers
  /// pass the navigation to [ListingDetailsScreen] (or their own action).
  final VoidCallback onTap;

  /// Optional full-width strip **under** the photo + details row, used by the
  /// owner/admin screens for their action buttons. The photo keeps filling
  /// [height]; the footer simply makes the card taller.
  final Widget? footer;

  /// Optional small pill rendered on the price row (approval status, expiry).
  final Widget? statusChip;

  /// Flex of the photo panel. Defaults to 3, i.e. 30% of the tile width.
  final int imageFlex;

  /// Overrides the responsive tile height from [heightFor].
  final double? height;

  /// Optional card fill, used to highlight rows (e.g. admin multi-select).
  final Color? color;

  final EdgeInsetsGeometry margin;

  /// One price colour for every listing surface. Previously category pages
  /// used green while home used blue, which made the same listing look like
  /// two different products.
  static const Color priceColor = AppColors.primary;

  /// Tile height for the current screen. Laptops/desktop get the taller,
  /// more spacious tile; phones get the compact one.
  static double heightFor(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= ResponsiveLayout.desktopWidth
          ? 168
          : 134;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final desktop = MediaQuery.sizeOf(context).width >= ResponsiveLayout.desktopWidth;
    final featuredLabel = Provider.of<LanguageProvider>(context).tr('featured_badge');

    final card = Card(
      margin: margin,
      color: color,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: height ?? heightFor(context),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    flex: imageFlex,
                    child: ListingImageView(
                      imageUrl: listing?['image_url'],
                      width: double.infinity,
                      height: double.infinity,
                      thumbWidth: 320,
                      thumbHeight: 420,
                      quality: 65,
                    ),
                  ),
                  Container(width: 1, color: scheme.outlineVariant),
                  Expanded(
                    flex: 10 - imageFlex,
                    child: _ListingTileDetails(
                      listing: listing,
                      desktop: desktop,
                      statusChip: statusChip,
                    ),
                  ),
                ],
              ),
            ),
            ?footer,
          ],
        ),
      ),
    );

    if (listing?['featured'] != true) return card;
    return Stack(
      children: [
        card,
        Positioned(top: 0, left: 0, child: GoldenStrip(label: featuredLabel)),
      ],
    );
  }
}

/// Right-hand 70% panel of [ListingTileCard].
class _ListingTileDetails extends StatelessWidget {
  const _ListingTileDetails({
    required this.listing,
    required this.desktop,
    this.statusChip,
  });

  final dynamic listing;
  final bool desktop;
  final Widget? statusChip;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    final title = (listing?['title'] ?? '').toString().trim();
    final location = (listing?['location'] ?? '').toString().trim();
    final district = (listing?['district'] ?? '').toString().trim();
    final type = (listing?['type'] ?? '').toString().trim();
    final price = (listing?['price'] ?? '').toString().trim();
    final ratingCount = (listing?['rating_count'] as num?)?.toInt() ?? 0;

    // `type` and `district` were previously either missing or hidden behind a
    // ListTile subtitle; the wider 70% panel now has room for them.
    final where = <String>[
      if (type.isNotEmpty) type,
      if (location.isNotEmpty) location,
      if (desktop && district.isNotEmpty && district != location) district,
    ].join(' • ');

    final priceText = price.isNotEmpty
        ? '\u20B9$price'
        : Provider.of<LanguageProvider>(context).tr('contact_for_pricing');

    return Padding(
      padding: EdgeInsets.fromLTRB(desktop ? 14 : 12, desktop ? 14 : 10, 12, desktop ? 14 : 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title.isEmpty ? ' ' : title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: desktop ? 17 : 15.5,
              fontWeight: FontWeight.w700,
              height: 1.2,
              color: scheme.onSurface,
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (ratingCount > 0) RatingBadge(listing: listing, size: desktop ? 15 : 13),
              if (ratingCount > 0) const SizedBox(height: 4),
              if (where.isNotEmpty)
                Row(
                  children: [
                    Icon(Icons.location_on, size: desktop ? 16 : 14, color: ListingTileCard.priceColor),
                    const SizedBox(width: 3),
                    Expanded(
                      child: Text(
                        where,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: desktop ? 13.5 : 12.5,
                          height: 1.2,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
            ],
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Text(
                  priceText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: desktop ? 19 : 16,
                    fontWeight: FontWeight.w800,
                    color: ListingTileCard.priceColor,
                  ),
                ),
              ),
              ?statusChip,
            ],
          ),
        ],
      ),
    );
  }
}