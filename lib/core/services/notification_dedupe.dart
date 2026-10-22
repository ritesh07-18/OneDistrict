/// Cross-source de-duplication for hover notifications.
///
/// One grocery / listing event reaches the app from two independent channels:
/// Supabase Realtime (see `NotificationService`) and FCM (see `FCMService`).
/// Both raise a hover toast, so without a shared guard the user would see the
/// same update twice. Whichever source arrives first claims the key; the
/// others recognise it and stay quiet.
class NotificationDedupe {
  NotificationDedupe._();

  /// Two deliveries of the same event land within this span of each other.
  static const Duration window = Duration(seconds: 4);

  /// Safety net so the map never grows without bound.
  static const Duration _maxAge = Duration(minutes: 5);

  static final Map<String, DateTime> _seen = <String, DateTime>{};

  /// Returns `true` when [key] was already handled inside [window].
  ///
  /// Otherwise records [key] and returns `false` — the caller should proceed
  /// to show its notification.
  static bool hit(String key) {
    final now = DateTime.now();
    _seen.removeWhere((_, at) => now.difference(at) > _maxAge);
    final previous = _seen[key];
    if (previous != null && now.difference(previous) <= window) return true;
    _seen[key] = now;
    return false;
  }

  /// Key for a grocery order event.
  ///
  /// [scope] keeps distinct steps of the flow apart (the notification `type`,
  /// a status label, or `new` for the order-created event) while still letting
  /// the Realtime row and the FCM push for the *same* step collapse together.
  static String? forOrder(Object? orderId, [String? scope]) {
    final id = int.tryParse(orderId?.toString() ?? '');
    if (id == null || id <= 0) return null;
    final suffix = (scope ?? '').trim();
    return suffix.isEmpty ? 'order:$id' : 'order:$id:$suffix';
  }

  /// Key for a listing event (approval, expiry reminder, admin broadcast).
  static String? forListing(Object? listingId) {
    final id = int.tryParse(listingId?.toString() ?? '');
    if (id == null || id <= 0) return null;
    return 'listing:$id';
  }

  /// Fallback key for a message that carries no id — collapses the Realtime
  /// row and the FCM push of one text-only broadcast.
  static String? forText(Object? title, Object? body) {
    final t = (title ?? '').toString().trim();
    if (t.isEmpty) return null;
    return 'text:$t|${(body ?? '').toString().trim()}';
  }
}
