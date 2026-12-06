import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/constants.dart';
import '../core/failure.dart';
import '../core/result.dart';
import '../models/seat_preferences.dart';

/// Saved seat preferences. Firestore (`users/{uid}.seatPreferences`) is the
/// source of truth so they follow the user across devices; a per-user copy in
/// SharedPreferences makes them available instantly and offline.
class SeatPreferencesRepository {
  SeatPreferencesRepository({
    required SharedPreferences prefs,
    FirebaseFirestore? firestore,
  })  : _prefs = prefs,
        _firestore = firestore ?? FirebaseFirestore.instance;

  final SharedPreferences _prefs;
  final FirebaseFirestore _firestore;

  static const String field = 'seatPreferences';

  String _key(String uid) => 'seat_preferences_v1.$uid';

  SeatPreferences loadCached(String uid) {
    final raw = _prefs.getString(_key(uid));
    if (raw == null) return const SeatPreferences();
    try {
      return SeatPreferences.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return const SeatPreferences();
    }
  }

  /// Latest preferences: Firestore when reachable, otherwise the cached copy.
  Future<SeatPreferences> load(String uid) async {
    try {
      final doc = await _firestore
          .collection(AppConstants.usersCollection)
          .doc(uid)
          .get();
      final remote = doc.data()?[field];
      if (remote is Map<String, dynamic>) {
        final prefs = SeatPreferences.fromJson(remote);
        await _prefs.setString(_key(uid), jsonEncode(prefs.toJson()));
        return prefs;
      }
    } catch (_) {
      // Offline or permission problem: fall through to the cached copy.
    }
    return loadCached(uid);
  }

  Future<Result<void>> save(String uid, SeatPreferences preferences) async {
    await _prefs.setString(_key(uid), jsonEncode(preferences.toJson()));
    try {
      await _firestore.collection(AppConstants.usersCollection).doc(uid).set(
        {field: preferences.toJson()},
        SetOptions(merge: true),
      );
      return const Success(null);
    } catch (e) {
      return ResultFailure(
        DatabaseFailure('Saved on this device, but could not sync online: $e'),
      );
    }
  }
}
