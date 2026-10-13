import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:onedistrict/core/utils/image_utils.dart';
import 'package:onedistrict/core/widgets/image_placeholder.dart';

/// Loads one listing photo and falls back to the raw storage URL when the
/// optimised one is rejected.
///
/// Supabase's image-transform endpoint (`/storage/v1/render/image/public/…`)
/// answers **403** on any project without Image Transformations enabled, and it
/// does so regardless of auth headers — so a single unoptimised photo would
/// otherwise leave *every* listing photo blank.
///
/// The first rejection clears [ImageUrlResolver.transformUsable] so no further
/// photo wastes a doomed request, while each already-mounted image still retries
/// once against the raw URL.
class ListingNetworkImage extends StatefulWidget {
  const ListingNetworkImage({
    super.key,
    required this.imageUrl,
    this.fit = BoxFit.cover,
    this.reqWidth = 400,
    this.reqHeight = 300,
    this.quality = 70,
    this.resize = 'cover',
    this.placeholderIcon = Icons.image,
    this.errorIcon = Icons.image_outlined,
    this.iconSize,
    this.width,
    this.height,
  });

  /// A **single** image URL — one element of [parseImageUrls], not the raw
  /// comma-joined column.
  final String imageUrl;

  final BoxFit fit;

  /// Transformation hints; ignored when the project cannot serve transforms.
  final int reqWidth;
  final int reqHeight;
  final int quality;
  final String resize;

  final IconData placeholderIcon;
  final IconData errorIcon;
  final double? iconSize;
  final double? width;
  final double? height;

  @override
  State<ListingNetworkImage> createState() => _ListingNetworkImageState();
}

class _ListingNetworkImageState extends State<ListingNetworkImage> {
  /// Set once this photo has been retried against the raw URL.
  String? _rawRetry;

  /// The raw URL this photo should use, or null to let the resolver decide.
  String? get _forcedRaw => _rawRetry;

  String _resolve() {
    final forced = _forcedRaw;
    if (forced != null) return forced;
    return ImageUrlResolver.resolve(
      widget.imageUrl,
      width: widget.reqWidth,
      height: widget.reqHeight,
      quality: widget.quality,
      resize: widget.resize,
    );
  }

  /// Retries this photo against the raw URL, once. Returns false when the URL
  /// that failed was already the raw one, so the caller can give up.
  bool _fallBackToRaw(String failedUrl) {
    final retry = ImageUrlResolver.retryAfterFailure(failedUrl);
    if (retry == null) return false;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _rawRetry = retry);
    });
    return true;
  }

  /// Shown when even the raw URL failed — the object is missing or the bucket is
  /// not public, which is a real data problem rather than a transform one.
  Widget _broken() {
    final scheme = Theme.of(context).colorScheme;
    return ColoredBox(
      color: scheme.surfaceContainerHighest,
      child: Center(
        child: Icon(
          widget.errorIcon,
          size: widget.iconSize,
          color: scheme.onSurfaceVariant,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final url = _resolve();
    return CachedNetworkImage(
      imageUrl: url,
      fit: widget.fit,
      width: widget.width,
      height: widget.height,
      // Decode at the size we actually requested (server transform dims) so
      // full-resolution bitmaps never land in the image cache.
      memCacheWidth: widget.reqWidth,
      memCacheHeight: widget.reqHeight,
      placeholder: (_, _) => ImagePlaceholder(icon: widget.placeholderIcon),
      errorWidget: (_, _, _) {
        if (_fallBackToRaw(url)) {
          return ImagePlaceholder(icon: widget.placeholderIcon);
        }
        return _broken();
      },
    );
  }
}
