/// Splits a listing's `image_url` value into its individual image URLs.
///
/// Multiple images are stored in the column as a comma-separated list. This
/// parses and cleans that list, dropping any empty entries.
List<String> parseImageUrls(String? raw) {
  if (raw == null || raw.isEmpty) return const [];
  return raw
      .split(',')
      .map((e) => e.trim())
      .where((e) => e.isNotEmpty)
      .toList();
}

/// Returns the first image URL of a listing (used for card thumbnails), or
/// null when there are no images.
String? firstImageUrl(String? raw) {
  final urls = parseImageUrls(raw);
  return urls.isEmpty ? null : urls.first;
}

const String _objectMarker = '/storage/v1/object/public/';
const String _renderMarker = '/storage/v1/render/image/public/';

/// True when [url] is a Supabase Storage URL, i.e. one that has an optimised
/// (`render/image`) variant worth trying.
bool isSupabaseStorageUrl(String url) =>
    url.contains('/storage/v1/');

/// Rewrites a Supabase public object URL so it routes through the image
/// render service (`/storage/v1/render/image/public/...`), which returns
/// transformed, cached crops when the project has Image Transformations
/// enabled. The plain `/object/public/` path ignores query params.
///
/// Note that this endpoint answers **403** on projects without Image
/// Transformations, so callers must be able to fall back to [rawImageUrl].
String renderImageUrl(String url) =>
    url.contains(_objectMarker) ? url.replaceFirst(_objectMarker, _renderMarker) : url;

/// The URL exactly as it was stored — i.e. what `getPublicUrl` returned at
/// upload time. This always resolves for a public bucket and needs no extra
/// project configuration, so it is the safe fallback when the optimised URL
/// is rejected.
String rawImageUrl(String url) => url.contains(_renderMarker)
    ? url.replaceFirst(_renderMarker, _objectMarker)
    : url;

/// Appends transformation [params] to [url], respecting any query string it
/// already carries.
///
/// A bare `?` append corrupts signed URLs and admin-pasted URLs, which already
/// have one, producing `…?token=…?width=400` and a hard 400 from the server.
String _withParams(String url, Map<String, String> params) {
  if (url.isEmpty) return '';
  final query = params.entries.map((e) => '${e.key}=${e.value}').join('&');
  return '$url${url.contains('?') ? '&' : '?'}$query';
}

/// Builds the URL to request for a **single** image [url].
///
/// Set [transform] to false to get [rawImageUrl] with no query string, which
/// is the only form a project without Image Transformations will serve.
String imageRequestUrl(
  String url, {
  int width = 400,
  int height = 300,
  int quality = 70,
  String resize = 'cover',
  bool transform = true,
}) {
  if (url.isEmpty) return '';
  if (!transform || !isSupabaseStorageUrl(url)) return rawImageUrl(url);
  return _withParams(renderImageUrl(url), {
    'width': '$width',
    'height': '$height',
    'resize': resize,
    'quality': '$quality',
  });
}

/// Number of images stored on a listing.
int imageCount(String? raw) => parseImageUrls(raw).length;

/// Remembers whether this Supabase project can serve optimised image URLs.
///
/// Kept separate from the widgets so the decision can be exercised without a
/// network round trip.
class ImageUrlResolver {
  ImageUrlResolver._();

  /// Flipped off the first time a transform URL is rejected.
  static bool transformUsable = true;

  static void reset() => transformUsable = true;

  /// The URL to request for a single image [url].
  ///
  /// Uses the optimised endpoint while it is known to work; otherwise the raw
  /// object URL, which a public bucket always serves.
  static String resolve(
    String url, {
    int width = 400,
    int height = 300,
    int quality = 70,
    String resize = 'cover',
    bool? transform,
  }) {
    final wants = transform ?? transformUsable;
    return imageRequestUrl(
      url,
      width: width,
      height: height,
      quality: quality,
      resize: resize,
      transform: wants,
    );
  }

  /// Records that [failedUrl] was rejected and returns the URL worth retrying.
  ///
  /// The query string is dropped: transform parameters mean nothing to the
  /// object endpoint, and a leftover `?width=…` would just 404.
  ///
  /// Returns null when there is nothing left to try — a non-Supabase URL, or a
  /// raw URL that already failed — so the caller stops instead of looping.
  static String? retryAfterFailure(String failedUrl) {
    if (!isSupabaseStorageUrl(failedUrl)) return null;
    final bare = rawImageUrl(failedUrl).split('?').first;
    if (bare == failedUrl) return null;
    transformUsable = false;
    return bare;
  }
}

String thumbnailUrl(String? url, {int width = 400, int height = 300, int quality = 70}) {
  final first = firstImageUrl(url);
  if (first == null) return '';
  return imageRequestUrl(first, width: width, height: height, quality: quality);
}

/// Thumbnail URL for the image at [index] of a listing's comma-separated
/// [raw] value. Returns an empty string when [index] is out of range.
///
/// Use this (or [imageCount]) instead of [thumbnailUrl] whenever a listing can
/// carry more than one photo, otherwise every photo after the first is dropped
/// and never displayed.
String thumbnailUrlAt(String? raw, int index, {int width = 400, int height = 300, int quality = 70}) {
  final urls = parseImageUrls(raw);
  if (index < 0 || index >= urls.length) return '';
  return imageRequestUrl(urls[index], width: width, height: height, quality: quality);
}

String bannerImageUrl(String? url, {int width = 1200, int height = 675, int quality = 70}) {
  if (url == null || url.isEmpty) return '';
  return imageRequestUrl(url, width: width, height: height, quality: quality, resize: 'contain');
}

String detailImageUrl(String? url) {
  if (url == null || url.isEmpty) return '';
  return imageRequestUrl(url, width: 800, height: 800, resize: 'contain');
}