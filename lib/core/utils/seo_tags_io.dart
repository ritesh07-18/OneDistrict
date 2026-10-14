/// No-op SEO helper for non-web platforms (Android / iOS / desktop). Web-only
/// behavior lives in `seo_tags_web.dart` via the conditional import in
/// `seo_tags.dart`.
class SeoTags {
  const SeoTags();

  void set({
    required String title,
    String? description,
    String? keywords,
    String? canonical,
  }) {}
}
