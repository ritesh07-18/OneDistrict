import 'package:onedistrict/core/utils/web_url_io.dart'
    if (dart.library.html) 'package:onedistrict/core/utils/web_url_web.dart';

export 'package:onedistrict/core/utils/web_url_io.dart'
    if (dart.library.html) 'package:onedistrict/core/utils/web_url_web.dart'
    show configureWebUrlStrategy;

/// Browser address-bar / history helper. On web it mirrors the in-app route
/// stack into `window.history`; on mobile it is a no-op. Safe to call from any
/// screen without a `kIsWeb` guard.
final WebUrl webUrl = WebUrl();
