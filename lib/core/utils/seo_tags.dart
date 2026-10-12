import 'package:onedistrict/core/utils/seo_tags_io.dart'
    if (dart.library.html) 'package:onedistrict/core/utils/seo_tags_web.dart';

/// Updates the browser document title + meta description on web. On mobile /
/// desktop (non-web) builds this resolves to the IO stub - a no-op - so it is
/// safe to call from any screen without a `kIsWeb` guard.
const SeoTags seo = SeoTags();
