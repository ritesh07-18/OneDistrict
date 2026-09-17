/// No-op SEO helper for non-web platforms (Android / iOS / desktop). Web-only
/// behavior lives in [seo_helper_web] via the conditional import in
/// [seo_helper].
class SeoTags {
  const SeoTags();

  void set({required String title, String? description}) {}
}