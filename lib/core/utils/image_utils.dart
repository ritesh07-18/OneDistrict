String thumbnailUrl(String? url, {int width = 400, int height = 300}) {
  if (url == null || url.isEmpty) return '';
  return '$url?width=$width&height=$height&resize=cover';
}

String detailImageUrl(String? url) {
  if (url == null || url.isEmpty) return '';
  return '$url?width=1200&height=900&resize=contain';
}
