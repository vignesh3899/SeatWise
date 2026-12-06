import '../core/constants.dart';
import '../core/failure.dart';
import '../core/guard.dart';
import '../core/result.dart';
import '../core/route_math.dart';
import '../models/emergency_facility.dart';
import '../models/route_context.dart';
import '../services/connectivity_service.dart';
import '../services/overpass_service.dart';

/// Finds hospitals, police stations and 24/7 facilities along the route.
class EmergencyRepository {
  EmergencyRepository({
    required OverpassService overpass,
    required ConnectivityService connectivity,
  })  : _overpass = overpass,
        _connectivity = connectivity;

  final OverpassService _overpass;
  final ConnectivityService _connectivity;

  Future<Result<List<EmergencyFacility>>> findAlongRoute(
    RouteContext route, {
    double radiusMeters = AppConstants.emergencyRadiusMeters,
  }) async {
    if (!await _connectivity.isOnline) {
      return const ResultFailure(NetworkFailure());
    }
    final corridor = RouteCorridor.fromPolyline(route.polyline);
    if (!corridor.isUsable) {
      return const ResultFailure(
        EngineFailure('This route is too short to search.'),
      );
    }
    return guardRemote(
      () => _overpass.findEmergencyFacilities(
        corridor,
        radiusMeters: radiusMeters,
      ),
      what: 'load emergency stops',
    );
  }
}
