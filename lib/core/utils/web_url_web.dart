// This file is compiled ONLY for web builds via the conditional import in
// web_url.dart, so dart:html never leaks into mobile/desktop binaries.
// ignore: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:html' as html;

// ignore: depend_on_referenced_packages
import 'package:flutter_web_plugins/url_strategy.dart';

/// Thin wrapper around the browser History API. OneDistrict keeps its
/// imperative `Navigator` stack and mirrors the top-most route's location into
/// the address bar, so refreshing the page (or sharing a link) lands back on the
/// same screen.
class WebUrl {
  void Function(String path)? _handler;
  bool _listening = false;

  String get path {
    final p = html.window.location.pathname;
    return (p == null || p.isEmpty) ? '/' : p;
  }

  void replace(String path) => html.window.history.replaceState(null, '', path);

  void push(String path) => html.window.history.pushState(null, '', path);

  void setPopHandler(void Function(String path) handler) {
    _handler = handler;
    if (_listening) return;
    _listening = true;
    html.window.onPopState.listen((_) => _handler?.call(path));
  }
}

/// Switch Flutter's URL strategy from hash (`/#/grocery`) to path
/// (`/grocery`) so deep links are clean. Must run before `runApp`.
void configureWebUrlStrategy() => usePathUrlStrategy();
