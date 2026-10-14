// This file is compiled ONLY for web builds via the conditional import in
// seo_tags.dart, so dart:html never leaks into mobile/desktop binaries.
// ignore: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:html' as html;

/// Web implementation of [SeoTags] that updates the live browser document
/// title, meta description/keywords and canonical link so search engines and
/// social shares pick up the current screen's content.
class SeoTags {
  const SeoTags();

  void set({
    required String title,
    String? description,
    String? keywords,
    String? canonical,
  }) {
    final trimmedTitle = title.trim();
    if (trimmedTitle.isNotEmpty) html.document.title = trimmedTitle;
    _setMeta('description', description);
    _setMeta('keywords', keywords);
    if (canonical != null && canonical.trim().isNotEmpty) {
      _setCanonical(canonical.trim());
    }
  }

  void _setMeta(String name, String? content) {
    if (content == null || content.trim().isEmpty) return;
    final value = content.trim();
    final meta = html.document.querySelector('meta[name="$name"]');
    if (meta != null) {
      meta.setAttribute('content', value);
    } else {
      final node = html.MetaElement()
        ..name = name
        ..content = value;
      html.document.head?.append(node);
    }
  }

  void _setCanonical(String href) {
    final link = html.document.querySelector('link[rel="canonical"]');
    if (link != null) {
      link.setAttribute('href', href);
    } else {
      final node = html.LinkElement()
        ..rel = 'canonical'
        ..setAttribute('href', href);
      html.document.head?.append(node);
    }
  }
}
