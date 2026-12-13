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
import '../utils/background.dart';
import '../services/overpass_service.dart';
import '../services/report_parsers.dart';
import '../services/server_proxy.dart';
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
    required ServerProxy proxy,
    FirebaseFirestore? firestore,
  })  : _overpass = overpass,
        _connectivity = connectivity,
        _proxy = proxy,
        _firestore = firestore ?? FirebaseFirestore.instance;

  final OverpassService _overpass;
  final ConnectivityService _connectivity;
  final ServerProxy _proxy;
  final FirebaseFirestore _firestore;

  Future<Result<AlertsReport>> alertsAlongRoute(RouteContext route) async {
    if (!await _connectivity.isOnline) {
      return const ResultFailure(NetworkFailure());
    }
    final corridor = await buildCorridor(route.polyline);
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

  /// Submits a report through the `submitRouteReport` Cloud Function.
  ///
  /// The server checks the user and App Check, validates every field, rate
  /// limits the user, and stores the report WITHOUT any user id and with the
  /// location rounded to about 220 m. The precise position you send here is
  /// never saved. Clients cannot write reports directly (see firestore.rules).
  Future<Result<void>> submitReport({
    required AlertType type,
    required AlertSeverity severity,
    required GeoCoord location,
    String note = '',
  }) {
    return guardRemote<void>(
      () async {
        clearReportCache();
        await _proxy.call('submitRouteReport', {
          'type': type.name,
          'severity': severity.name,
          'note': note,
          'lat': location.lat,
          'lng': location.lng,
        });
      },
      what: 'submit your report',
    );
  }

  /// Flags a community alert as wrong or abusive. After
  /// `AppConstants.reportHideFlagCount` flags from different people it is hidden.
  Future<Result<void>> flagReport(String alertId) {
    final reportId = alertId.startsWith('c_') ? alertId.substring(2) : alertId;
    return guardRemote<void>(
      () async {
        clearReportCache();
        await _proxy.call('flagReport', {'kind': 'route', 'reportId': reportId});
      },
      what: 'flag this report',
    );
  }
}
