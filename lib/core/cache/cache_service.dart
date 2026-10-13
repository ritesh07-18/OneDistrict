class CacheService {
  static final Map<String, _CacheEntry> _memory = {};
  static const Duration _defaultTtl = Duration(minutes: 30);

  static List<dynamic>? get(String key) {
    final entry = _memory[key];
    if (entry == null) return null;
    if (DateTime.now().isAfter(entry.expiresAt)) {
      _memory.remove(key);
      return null;
    }
    // Hand back a shallow copy so callers that append/remove (e.g. pagination)
    // cannot mutate the cached list in place.
    return List<dynamic>.of(entry.data);
  }

  static void set(String key, List<dynamic> data, {Duration? ttl}) {
    _memory[key] = _CacheEntry(
      data: data,
      expiresAt: DateTime.now().add(ttl ?? _defaultTtl),
    );
  }

  static void invalidate(String key) {
    _memory.remove(key);
  }

  static void invalidateByPrefix(String prefix) {
    _memory.removeWhere((key, _) => key.startsWith(prefix));
  }

  static void invalidateAll() {
    _memory.clear();
  }
}

class _CacheEntry {
  final List<dynamic> data;
  final DateTime expiresAt;

  _CacheEntry({required this.data, required this.expiresAt});
}
