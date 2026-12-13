import '../core/constants.dart';
import '../core/failure.dart';
import '../core/guard.dart';
import '../core/result.dart';
import '../models/emergency_facility.dart';
import '../models/route_context.dart';
import '../services/connectivity_service.dart';
import '../utils/background.dart';
import '../services/overpass_service.dart';

/// Facilities found along a route and when they were loaded.
class EmergencyReport {
  const EmergencyReport({required this.facilities, required this.fetchedAt});

  final List<EmergencyFacility> facilities;
  final DateTime fetchedAt;
}

/// Finds hospitals, police stations and 24/7 facilities along the route.
class EmergencyRepository {
  EmergencyRepository({
    required OverpassService overpass,
    required ConnectivityService connectivity,
  })  : _overpass = overpass,
        _connectivity = connectivity;

  final OverpassService _overpass;
  final ConnectivityService _connectivity;

  Future<Result<EmergencyReport>> findAlongRoute(
    RouteContext route, {
    double radiusMeters = AppConstants.emergencyRadiusMeters,
  }) async {
    if (!await _connectivity.isOnline) {
      return const ResultFailure(NetworkFailure());
    }
    final corridor = await buildCorridor(route.polyline);
    if (!corridor.isUsable) {
      return const ResultFailure(
        EngineFailure('This route is too short to search.'),
      );
    }
      return guardRemote<EmergencyReport>(
      () async {
        final facilities = await _overpass.findEmergencyFacilities(
      corridor,
      radiusMeters: radiusMeters,
    );

    return EmergencyReport(
      facilities: facilities,
      fetchedAt: DateTime.now(),
    );
  },
  what: 'load emergency stops',
);
  }
}
