// This file is compiled ONLY for web builds via the conditional import in
// seo_helper.dart, so dart:html never leaks into mobile/desktop binaries.
// ignore: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:html' as html;

/// Web implementation of [SeoTags] that updates the live browser document
/// title and meta description so search engines and social shares pick up the
/// current screen's keywords.
class SeoTags {
  const SeoTags();

  void set({required String title, String? description}) {
    html.document.title = title;
    if (description != null && description.trim().isNotEmpty) {
      final meta = html.document.querySelector('meta[name="description"]');
      if (meta != null) {
        meta.setAttribute('content', description.trim());
      } else {
        final node = html.MetaElement()
          ..name = 'description'
          ..content = description.trim();
        html.document.head?.append(node);
      }
    }
  }
}