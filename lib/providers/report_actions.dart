import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants.dart';
import '../core/geo.dart';
import '../models/bus_stop.dart';
import '../models/geo_coord.dart';
import '../models/app_user.dart';
import '../models/route_alert.dart';
import '../models/route_context.dart';
import '../repositories/crowd_repository.dart';
import '../repositories/safety_repository.dart';
import '../services/location_service.dart';
import '../utils/background.dart';
import 'feature_providers.dart';
import 'providers.dart';
import 'route_insights_providers.dart';

/// Submits community reports. Each submission requires the traveller to be
/// physically near what they report (checked with a fresh GPS fix), which keeps
/// reports meaningful. This is a client-side courtesy check, not a security
/// boundary; firestore.rules enforces the structural limits.
///
/// Every method returns an error message, or null on success.
class ReportActions {
  ReportActions({
    required AppUser? Function() currentUser,
    required LocationService location,
    required SafetyRepository safety,
    required CrowdRepository crowd,
    required Future<RouteContext> Function(RouteContext route) resolveRoute,
  })  : _currentUser = currentUser,
        _location = location,
        _safety = safety,
        _crowd = crowd,
        _resolveRoute = resolveRoute;

  final AppUser? Function() _currentUser;
  final LocationService _location;
  final SafetyRepository _safety;
  final CrowdRepository _crowd;
  final Future<RouteContext> Function(RouteContext route) _resolveRoute;

  Future<String?> submitAlert({
    required RouteContext route,
    required AlertType type,
    required AlertSeverity severity,
    required String note,
  }) async {
    final user = _currentUser();
    if (user == null) return 'Please sign in to submit a report.';

    final here = await _currentPosition();
    if (here.error != null) return here.error;

    final resolved = await _resolveRoute(route);
    final corridor = await buildCorridor(resolved.polyline);
    final off = corridor.locate(here.coord!).offMeters;
    if (off > AppConstants.reportMaxRouteDistanceMeters) {
      return 'You can only report issues near your route. You are about '
          '${(off / 1000).toStringAsFixed(1)} km away from it.';
    }

    final result = await _safety.submitReport(
      type: type,
      severity: severity,
      location: here.coord!,
      note: note,
    );
    return result.when(onSuccess: (_) => null, onFailure: (f) => f.message);
  }

  /// Flags a community alert as wrong. Returns an error message or null.
  Future<String?> flagAlert(RouteAlert alert) async {
    if (_currentUser() == null) return 'Please sign in to flag a report.';
    final result = await _safety.flagReport(alert.id);
    return result.when(onSuccess: (_) => null, onFailure: (f) => f.message);
  }

  Future<String?> submitCrowd({
    required BusStop stop,
    required CrowdLevel level,
  }) async {
    final user = _currentUser();
    if (user == null) return 'Please sign in to submit a report.';

    final here = await _currentPosition();
    if (here.error != null) return here.error;

    final distance = Geo.distanceMeters(here.coord!, stop.location);
    if (distance > AppConstants.reportMaxStopDistanceMeters) {
      return 'Move closer to the stop to report its crowd level '
          '(you are about ${distance.round()} m away).';
    }

    final result = await _crowd.submitReport(
      stop: stop,
      level: level,
    );
    return result.when(onSuccess: (_) => null, onFailure: (f) => f.message);
  }

  Future<({GeoCoord? coord, String? error})> _currentPosition() async {
    final access = await _location.ensureAccess();
    if (access != LocationAccess.granted) {
      return (
        coord: null,
        error:
            'Location access is needed to confirm you are at the spot you are reporting.',
      );
    }
    final coord = await _location.currentCoord();
    if (coord == null) {
      return (
        coord: null,
        error: 'Could not get your position. Try again outdoors.'
      );
    }
    return (coord: coord, error: null);
  }
}

final reportActionsProvider = Provider<ReportActions>((ref) {
  return ReportActions(
    currentUser: () => ref.read(currentUserProvider),
    location: ref.read(locationServiceProvider),
    safety: ref.read(safetyRepositoryProvider),
    crowd: ref.read(crowdRepositoryProvider),
    resolveRoute: (route) =>
        ref.read(resolvedRouteProvider(route).future),
  );
});
