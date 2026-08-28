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

String thumbnailUrl(String? url, {int width = 400, int height = 300}) {
  final first = firstImageUrl(url);
  if (first == null) return '';
  return '$first?width=$width&height=$height&resize=cover';
}

String detailImageUrl(String? url) {
  if (url == null || url.isEmpty) return '';
  return '$url?width=1200&height=900&resize=contain';
}
