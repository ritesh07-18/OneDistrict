import 'package:flutter/material.dart';
import 'package:onedistrict/core/utils/image_utils.dart';
import 'package:onedistrict/core/widgets/image_placeholder.dart';
import 'package:onedistrict/core/widgets/listing_network_image.dart';

/// Renders **every** photo attached to a listing.
///
/// [imageUrl] is the raw `image_url` column, which stores a comma-separated
/// list of URLs (see [parseImageUrls]). A single photo renders as a plain
/// image; two or more render as a swipeable strip with dot indicators and a
/// `1/N` counter, so no uploaded photo is hidden behind the first one.
///
/// The widget keeps the exact box it is given via [height]/[width], so it can
/// replace a bare `CachedNetworkImage` in a card without changing layout.
class ListingImageView extends StatefulWidget {
  const ListingImageView({
    super.key,
    required this.imageUrl,
    this.height = 120,
    this.width = double.infinity,
    this.fit = BoxFit.cover,
    this.thumbWidth = 400,
    this.thumbHeight = 300,
    this.quality = 70,
  });

  /// Raw `image_url` value; may hold several comma-separated URLs.
  final String? imageUrl;
  final double height;
  final double width;
  final BoxFit fit;
  final int thumbWidth;
  final int thumbHeight;
  final int quality;

  @override
  State<ListingImageView> createState() => _ListingImageViewState();
}

class _ListingImageViewState extends State<ListingImageView> {
  final _controller = PageController();
  int _index = 0;

  @override
  void didUpdateWidget(ListingImageView oldWidget) {
    super.didUpdateWidget(oldWidget);
    // A recycled card now points at a different listing: rewind the strip.
    if (oldWidget.imageUrl != widget.imageUrl && _index != 0) {
      _index = 0;
      if (_controller.hasClients) _controller.jumpToPage(0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Widget _page(int index) {
    final urls = parseImageUrls(widget.imageUrl);
    if (index < 0 || index >= urls.length) return const ImagePlaceholder();
    return ListingNetworkImage(
      imageUrl: urls[index],
      fit: widget.fit,
      width: widget.width,
      height: widget.height,
      reqWidth: widget.thumbWidth,
      reqHeight: widget.thumbHeight,
      quality: widget.quality,
      placeholderIcon: Icons.image,
      errorIcon: Icons.image,
    );
  }

  @override
  Widget build(BuildContext context) {
    final total = imageCount(widget.imageUrl);

    if (total <= 1) {
      return SizedBox(
        height: widget.height,
        width: widget.width,
        child: total == 1 ? _page(0) : const ImagePlaceholder(),
      );
    }

    return SizedBox(
      height: widget.height,
      width: widget.width,
      child: Stack(
        fit: StackFit.expand,
        children: [
          PageView.builder(
            controller: _controller,
            itemCount: total,
            onPageChanged: (i) => setState(() => _index = i),
            itemBuilder: (context, index) => _page(index),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 8,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(total, (i) {
                final active = i == _index;
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  height: 6,
                  width: active ? 18 : 6,
                  decoration: BoxDecoration(
                    color: active ? Colors.white : Colors.white70,
                    borderRadius: BorderRadius.circular(3),
                    boxShadow: const [
                      BoxShadow(color: Colors.black26, blurRadius: 3),
                    ],
                  ),
                );
              }),
            ),
          ),
          Positioned(
            top: 8,
            right: 8,
            child: _PhotoCountBadge(count: total),
          ),
        ],
      ),
    );
  }
}

/// Small photo-count pill, e.g. `1/3`.
class _PhotoCountBadge extends StatelessWidget {
  const _PhotoCountBadge({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.black54,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.photo_library_outlined, size: 11, color: Colors.white),
          const SizedBox(width: 3),
          Text(
            '$count',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

/// Compact listing photo for spots too small to swipe (list tiles, search
/// results). Shows the first photo plus a count badge when the listing has
/// more, so the extra photos are discoverable instead of silently hidden.
class ListingImageThumb extends StatelessWidget {
  const ListingImageThumb({
    super.key,
    required this.imageUrl,
    this.size = 56,
    this.radius = 10,
    this.iconSize = 20,
  });

  final String? imageUrl;
  final double size;
  final double radius;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final urls = parseImageUrls(imageUrl);
    if (urls.isEmpty) {
      return SizedBox(
        width: size,
        height: size,
        child: Icon(Icons.image, size: iconSize, color: Colors.grey),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ListingNetworkImage(
              imageUrl: urls.first,
              reqWidth: 160,
              reqHeight: 160,
              quality: 60,
              placeholderIcon: Icons.image,
              errorIcon: Icons.image,
              iconSize: iconSize,
            ),
            if (urls.length > 1)
              Positioned(
                right: 2,
                bottom: 2,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                  decoration: BoxDecoration(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.photo_library_outlined, size: iconSize * 0.5, color: Colors.white),
                      const SizedBox(width: 2),
                      Text(
                        '${urls.length}',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: iconSize * 0.55,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}