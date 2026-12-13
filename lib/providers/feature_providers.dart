import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../engine/route_analyzer.dart';
import '../engine/seat_advisor.dart';
import '../repositories/account_repository.dart';
import '../repositories/coverage_repository.dart';
import '../repositories/crowd_repository.dart';
import '../repositories/emergency_repository.dart';
import '../repositories/journey_session_store.dart';
import '../repositories/safety_repository.dart';
import '../repositories/seat_preferences_repository.dart';
import '../repositories/trusted_contacts_repository.dart';
import '../services/launcher_service.dart';
import '../services/location_service.dart';
import '../services/notification_service.dart';
import '../services/opencellid_service.dart';
import 'providers.dart';

/// Dependency graph for the Phase 2 features. Kept next to (not inside)
/// `providers.dart`, which still owns the shared services these build on.

// --- Services ----------------------------------------------------------------

final locationServiceProvider =
    Provider<LocationService>((ref) => LocationService());

final notificationServiceProvider =
    Provider<NotificationService>((ref) => NotificationService());

final launcherServiceProvider =
    Provider<LauncherService>((ref) => LauncherService());

final openCellIdServiceProvider = Provider<OpenCellIdService>(
  (ref) => OpenCellIdService(
    ref.watch(apiClientProvider),
    proxy: ref.watch(serverProxyProvider),
  ),
);

// --- Engines (pure, stateless) -----------------------------------------------

final routeAnalyzerProvider =
    Provider<RouteAnalyzer>((ref) => const RouteAnalyzer());

final seatAdvisorProvider = Provider<SeatAdvisor>((ref) => const SeatAdvisor());

// --- Repositories ------------------------------------------------------------

final emergencyRepositoryProvider = Provider<EmergencyRepository>(
  (ref) => EmergencyRepository(
    overpass: ref.watch(overpassServiceProvider),
    connectivity: ref.watch(connectivityServiceProvider),
  ),
);

final safetyRepositoryProvider = Provider<SafetyRepository>(
  (ref) => SafetyRepository(
    overpass: ref.watch(overpassServiceProvider),
    connectivity: ref.watch(connectivityServiceProvider),
    proxy: ref.watch(serverProxyProvider),
  ),
);

final crowdRepositoryProvider = Provider<CrowdRepository>(
  (ref) => CrowdRepository(
    overpass: ref.watch(overpassServiceProvider),
    connectivity: ref.watch(connectivityServiceProvider),
    proxy: ref.watch(serverProxyProvider),
  ),
);

final coverageRepositoryProvider = Provider<CoverageRepository>(
  (ref) => CoverageRepository(
    service: ref.watch(openCellIdServiceProvider),
    connectivity: ref.watch(connectivityServiceProvider),
  ),
);

final seatPreferencesRepositoryProvider = Provider<SeatPreferencesRepository>(
  (ref) =>
      SeatPreferencesRepository(prefs: ref.watch(sharedPreferencesProvider)),
);

final trustedContactsRepositoryProvider = Provider<TrustedContactsRepository>(
  (ref) => TrustedContactsRepository(ref.watch(sharedPreferencesProvider)),
);

final journeySessionStoreProvider = Provider<JourneySessionStore>(
  (ref) => JourneySessionStore(ref.watch(sharedPreferencesProvider)),
);

/// True while the device has a network connection. Starts with the current
/// state, then follows changes.
final onlineStatusProvider = StreamProvider<bool>((ref) async* {
  final connectivity = ref.watch(connectivityServiceProvider);
  yield await connectivity.isOnline;
  yield* connectivity.onStatusChange;
});

final accountRepositoryProvider = Provider<AccountRepository>(
  (ref) => AccountRepository(
    proxy: ref.watch(serverProxyProvider),
    prefs: ref.watch(sharedPreferencesProvider),
  ),
);
