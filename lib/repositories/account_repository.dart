import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/failure.dart';
import '../core/guard.dart';
import '../core/result.dart';
import '../services/server_proxy.dart';

/// Permanently deletes the signed-in user's account and data.
///
/// Order matters:
///  1. Re-enter the password (Firebase and the server both require a recent
///     sign-in for such a destructive action).
///  2. The `deleteUserData` Cloud Function removes the user's journeys,
///     feedback, profile, community reports and rate-limit records, then the
///     sign-in account itself. Nothing is left behind on the server.
///  3. Data kept only on this phone (trusted contacts, seat preferences, the
///     saved live journey) is cleared.
class AccountRepository {
  AccountRepository({
    required ServerProxy proxy,
    required SharedPreferences prefs,
    FirebaseAuth? auth,
  })  : _proxy = proxy,
        _prefs = prefs,
        _auth = auth ?? FirebaseAuth.instance;

  final ServerProxy _proxy;
  final SharedPreferences _prefs;
  final FirebaseAuth _auth;

  Future<Result<void>> deleteAccount({required String password}) async {
    final user = _auth.currentUser;
    final email = user?.email;
    if (user == null || email == null) {
      return const ResultFailure(AuthFailure('You are not signed in.'));
    }

    try {
      await user.reauthenticateWithCredential(
        EmailAuthProvider.credential(email: email, password: password),
      );
    } on FirebaseAuthException catch (e) {
      final wrong = e.code == 'wrong-password' ||
          e.code == 'invalid-credential' ||
          e.code == 'invalid-password';
      return ResultFailure(
        AuthFailure(wrong ? 'That password is not correct.' : 'Could not confirm your password (${e.code}).'),
      );
    } catch (e) {
      return ResultFailure(AuthFailure('Could not confirm your password: $e'));
    }

    final uid = user.uid;
    final remote = await guardRemote<void>(
      () async {
        await _proxy.call('deleteUserData', const {});
      },
      what: 'delete your data',
    );
    if (remote.isFailure) return remote;

    await _clearLocal(uid);
    try {
      await _auth.signOut();
    } catch (_) {
      // The account no longer exists on the server; local sign-out is best effort.
    }
    return const Success(null);
  }

  Future<void> _clearLocal(String uid) async {
    for (final key in _prefs.getKeys().toList()) {
      if (key.endsWith('.$uid')) await _prefs.remove(key);
    }
  }
}
