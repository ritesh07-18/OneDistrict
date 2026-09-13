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

/// Rewrites a Supabase public object URL so it routes through the image
/// render service (
/// `/storage/v1/render/image/public/...`), which returns transformed,
/// cached crops. The plain `/object/public/` path ignores query params.
String _renderImageUrl(String url) {
  const marker = '/storage/v1/object/public/';
  const render = '/storage/v1/render/image/public/';
  return url.contains(marker) ? url.replaceFirst(marker, render) : url;
}

String thumbnailUrl(String? url, {int width = 400, int height = 300, int quality = 70}) {
  final first = firstImageUrl(url);
  if (first == null) return '';
  return '${_renderImageUrl(first)}?width=$width&height=$height&resize=cover&quality=$quality';
}

String bannerImageUrl(String? url, {int width = 1200, int height = 675, int quality = 70}) {
  if (url == null || url.isEmpty) return '';
  return '${_renderImageUrl(url)}?width=$width&height=$height&resize=contain&quality=$quality';
}

String detailImageUrl(String? url) {
  if (url == null || url.isEmpty) return '';
  return '${_renderImageUrl(url)}?width=800&height=800&resize=contain&quality=70';
}
