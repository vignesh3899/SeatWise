import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/failure.dart';
import '../core/result.dart';
import '../models/seat_preferences.dart';
import 'feature_providers.dart';
import 'providers.dart';

/// Loads and saves the signed-in user's seat preferences.
class SeatPreferencesController extends AsyncNotifier<SeatPreferences> {
  @override
  Future<SeatPreferences> build() async {
    final user = ref.watch(currentUserProvider);
    if (user == null) return const SeatPreferences();
    return ref.read(seatPreferencesRepositoryProvider).load(user.uid);
  }

  /// Applies [preferences] immediately and syncs them in the background. The
  /// returned result reports a sync problem; the local copy is saved anyway.
  Future<Result<void>> save(SeatPreferences preferences) async {
    final user = ref.read(currentUserProvider);
    if (user == null) return const ResultFailure(AuthFailure('Not signed in.'));
    state = AsyncData(preferences);
    return ref
        .read(seatPreferencesRepositoryProvider)
        .save(user.uid, preferences);
  }
}

final seatPreferencesControllerProvider =
    AsyncNotifierProvider<SeatPreferencesController, SeatPreferences>(
  SeatPreferencesController.new,
);
