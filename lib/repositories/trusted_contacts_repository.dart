import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/live_journey.dart';

/// Trusted contacts for journey sharing. Stored ONLY on this device (never
/// uploaded), keyed by user id so accounts on a shared phone do not mix.
class TrustedContactsRepository {
  TrustedContactsRepository(this._prefs);

  final SharedPreferences _prefs;

  String _key(String uid) => 'trusted_contacts_v1.$uid';

  List<TrustedContact> load(String uid) {
    final raw = _prefs.getString(_key(uid));
    if (raw == null) return const [];
    try {
      return (jsonDecode(raw) as List<dynamic>)
          .map((e) => TrustedContact.fromJson(e as Map<String, dynamic>))
          .where((c) => c.name.isNotEmpty && c.phone.isNotEmpty)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> save(String uid, List<TrustedContact> contacts) {
    return _prefs.setString(
      _key(uid),
      jsonEncode(contacts.map((c) => c.toJson()).toList()),
    );
  }
}
