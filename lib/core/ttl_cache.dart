/// Small in-memory cache with per-entry expiry and in-flight de-duplication.
///
/// Used by the API services so that re-opening a screen (or two screens asking
/// for the same data at once) does not hit a rate-limited public API twice.
class TtlCache<K, V extends Object> {
  TtlCache({
    required this.ttl,
    this.maxEntries = 64,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final Duration ttl;
  final int maxEntries;
  final DateTime Function() _clock;

  final Map<K, _Entry<V>> _entries = {};
  final Map<K, Future<V>> _inFlight = {};

  /// Returns the cached value, or null when absent or expired.
  V? get(K key) {
    final entry = _entries[key];
    if (entry == null) return null;
    if (!_clock().isBefore(entry.expiresAt)) {
      _entries.remove(key);
      return null;
    }
    return entry.value;
  }

  void set(K key, V value) {
    _entries.remove(key);
    while (_entries.length >= maxEntries) {
      _entries.remove(_entries.keys.first); // oldest insertion first
    }
    _entries[key] = _Entry(value, _clock().add(ttl));
  }

  /// Returns the cached value or runs [loader] once, even if called
  /// concurrently. Failures are never cached.
  Future<V> getOrLoad(K key, Future<V> Function() loader) {
    final cached = get(key);
    if (cached != null) return Future<V>.value(cached);

    final pending = _inFlight[key];
    if (pending != null) return pending;

    final future = loader().then((value) {
      set(key, value);
      return value;
    }).whenComplete(() {
      // Block body on purpose: an arrow would return the removed future,
      // and whenComplete would then wait on itself forever.
      _inFlight.remove(key);
    });
    _inFlight[key] = future;
    return future;
  }

  void clear() {
    _entries.clear();
    _inFlight.clear();
  }

  int get length => _entries.length;
}

class _Entry<V> {
  _Entry(this.value, this.expiresAt);
  final V value;
  final DateTime expiresAt;
}
