// Browser Notification API bridge (web only).
//
// Mirrors the conditional-import pattern used by `core/utils/web_url.dart` so
// `dart:html` never leaks into mobile/desktop builds. Import this facade
// anywhere; on non-web platforms every method is a harmless no-op.
export 'package:onedistrict/core/services/web_notification_io.dart'
    if (dart.library.html) 'package:onedistrict/core/services/web_notification_web.dart'
    show WebNotification;
