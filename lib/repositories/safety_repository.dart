import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/constants.dart';
import '../core/failure.dart';
import '../core/guard.dart';
import '../core/result.dart';
import '../core/route_math.dart';
import '../models/geo_coord.dart';
import '../models/route_alert.dart';
import '../models/route_context.dart';
import '../services/connectivity_service.dart';
import '../services/overpass_service.dart';
import '../services/report_parsers.dart';
import 'cell_query.dart';

/// Alerts for a route, from two independent sources. One can fail without
/// hiding the other, so the screen shows what it has and says what is missing.
class AlertsReport {
  const AlertsReport({
    required this.alerts,
    required this.fetchedAt,
    this.mapDataFailure,
    this.communityFailure,
  });

  final List<RouteAlert> alerts;
  final DateTime fetchedAt;
  final Failure? mapDataFailure;
  final Failure? communityFailure;
}

/// Combines OpenStreetMap closures/roadworks (map data, not real-time) with
/// recent reports submitted by other SeatWise users.
class SafetyRepository {
  SafetyRepository({
    required OverpassService overpass,
    required ConnectivityService connectivity,
    FirebaseFirestore? firestore,
  })  : _overpass = overpass,
        _connectivity = connectivity,
        _firestore = firestore ?? FirebaseFirestore.instance;

  final OverpassService _overpass;
  final ConnectivityService _connectivity;
  final FirebaseFirestore _firestore;

  Future<Result<AlertsReport>> alertsAlongRoute(RouteContext route) async {
    if (!await _connectivity.isOnline) {
      return const ResultFailure(NetworkFailure());
    }
    final corridor = RouteCorridor.fromPolyline(route.polyline);
    if (!corridor.isUsable) {
      return const ResultFailure(
        EngineFailure('This route is too short to search.'),
      );
    }

    final results = await Future.wait([
      guardRemote(
        () => _overpass.findRoadAlerts(corridor),
        what: 'load road closures and roadworks',
      ),
      guardRemote(
        () => _communityAlerts(corridor),
        what: 'load community reports',
      ),
    ]);
    final osm = results[0];
    final community = results[1];

    if (osm.isFailure && community.isFailure) {
      return ResultFailure(osm.failureOrNull!);
    }

    final alerts = <RouteAlert>[
      ...?osm.valueOrNull,
      ...?community.valueOrNull,
    ]..sort((a, b) {
        final bySeverity = b.severity.index.compareTo(a.severity.index);
        return bySeverity != 0
            ? bySeverity
            : a.distanceAlongRouteMeters.compareTo(b.distanceAlongRouteMeters);
      });

    return Success(
      AlertsReport(
        alerts: alerts,
        fetchedAt: DateTime.now(),
        mapDataFailure: osm.failureOrNull,
        communityFailure: community.failureOrNull,
      ),
    );
  }

  Future<List<RouteAlert>> _communityAlerts(RouteCorridor corridor) async {
    final now = DateTime.now();
    final docs = await queryReportsByCells(
      _firestore,
      collection: AppConstants.routeReportsCollection,
      cells: corridor.reportCells(),
      since: now.subtract(AppConstants.alertReportWindow),
    );

    final alerts = <RouteAlert>[];
    for (final doc in docs) {
      final data = doc.data();
      final alert = ReportParsers.communityAlert(
        doc.id,
        data,
        timestampOr(data['createdAt'], now),
        corridor,
      );
      if (alert != null) alerts.add(alert);
    }
    return alerts;
  }

  /// Submits a report from the traveller's current position. The document id
  /// starts with the user id (enforced by firestore.rules) so no user id has
  /// to be stored inside the document where other users could read it.
  Future<Result<void>> submitReport({
    required String userId,
    required AlertType type,
    required AlertSeverity severity,
    required GeoCoord location,
    String note = '',
  }) async {
    try {
      final trimmed = note.trim();
      final id = '${userId}_${DateTime.now().millisecondsSinceEpoch}';
      await _firestore
          .collection(AppConstants.routeReportsCollection)
          .doc(id)
          .set({
        'type': type.name,
        'severity': severity.name,
        'note': trimmed.length > ReportParsers.maxNoteLength
            ? trimmed.substring(0, ReportParsers.maxNoteLength)
            : trimmed,
        'lat': location.lat,
        'lng': location.lng,
        'cellId': RouteMath.cellId(location),
        'createdAt': FieldValue.serverTimestamp(),
        'expireAt':
            Timestamp.fromDate(DateTime.now().add(const Duration(days: 1))),
      });
      return const Success(null);
    } catch (e) {
      return ResultFailure(DatabaseFailure('Could not submit your report: $e'));
    }
  }
}
