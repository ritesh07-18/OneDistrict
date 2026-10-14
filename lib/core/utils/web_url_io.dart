/// No-op stand-in for the web-only URL helper. Non-web platforms (Android /
/// iOS / desktop) never touch browser history, so every method here does
/// nothing. The real implementation lives in `web_url_web.dart` and is selected
/// via the conditional import in `web_url.dart`.
class WebUrl {
  String get path => '/';

  void replace(String path) {}

  void push(String path) {}

  void setPopHandler(void Function(String path) handler) {}
}

/// No-op on non-web platforms. Web builds switch Flutter to path-based URLs so
/// `/listing/12` (rather than `/#/listing/12`) reaches the app.
void configureWebUrlStrategy() {}
