import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/journey_session.dart';

/// Remembers the live journey in progress (on this device only) so it can be
/// resumed if the app is closed, crashes or is killed by Android. A corrupt or
/// stale entry is discarded, never an error.
class JourneySessionStore {
  JourneySessionStore(this._prefs);

  final SharedPreferences _prefs;

  String _key(String uid) => 'live_journey_session_v1.$uid';

  JourneySession? load(String uid, {DateTime? now}) {
    final raw = _prefs.getString(_key(uid));
    if (raw == null) return null;
    try {
      final session = JourneySession.tryParse(jsonDecode(raw));
      if (session != null && session.isFresh(now ?? DateTime.now())) {
        return session;
      }
    } catch (_) {
      // Fall through: treat as nothing to resume.
    }
    _prefs.remove(_key(uid));
    return null;
  }

  Future<void> save(String uid, JourneySession session) =>
      _prefs.setString(_key(uid), jsonEncode(session.toJson()));

  Future<void> clear(String uid) => _prefs.remove(_key(uid));
}
