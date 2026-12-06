import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/constants.dart';
import '../core/failure.dart';
import '../core/guard.dart';
import '../core/result.dart';
import '../core/route_math.dart';
import '../engine/crowd_estimator.dart';
import '../models/bus_stop.dart';
import '../models/route_context.dart';
import '../services/connectivity_service.dart';
import '../services/overpass_service.dart';
import '../services/report_parsers.dart';
import 'cell_query.dart';

/// Bus stops on the route plus the crowd level at each one. A stop only has a
/// level when it has recent community reports.
class StopsReport {
  const StopsReport({
    required this.stops,
    required this.estimates,
    required this.fetchedAt,
    this.reportsFailure,
  });

  final List<BusStop> stops;
  final Map<String, StopCrowdEstimate> estimates;
  final DateTime fetchedAt;

  /// Set when stops loaded but the crowd reports could not be read.
  final Failure? reportsFailure;

  StopCrowdEstimate estimateFor(String stopId) =>
      estimates[stopId] ?? StopCrowdEstimate(stopId: stopId);
}

class CrowdRepository {
  CrowdRepository({
    required OverpassService overpass,
    required ConnectivityService connectivity,
    FirebaseFirestore? firestore,
    CrowdEstimator estimator = const CrowdEstimator(),
  })  : _overpass = overpass,
        _connectivity = connectivity,
        _firestore = firestore ?? FirebaseFirestore.instance,
        _estimator = estimator;

  final OverpassService _overpass;
  final ConnectivityService _connectivity;
  final FirebaseFirestore _firestore;
  final CrowdEstimator _estimator;

  Future<Result<StopsReport>> loadStops(RouteContext route) async {
    if (!await _connectivity.isOnline) {
      return const ResultFailure(NetworkFailure());
    }
    final corridor = RouteCorridor.fromPolyline(route.polyline);
    if (!corridor.isUsable) {
      return const ResultFailure(
        EngineFailure('This route is too short to search.'),
      );
    }

    final stopsResult = await guardRemote(
      () => _overpass.findBusStops(corridor),
      what: 'load bus stops',
    );
    if (stopsResult.isFailure) return ResultFailure(stopsResult.failureOrNull!);
    final stops = stopsResult.valueOrNull ?? const <BusStop>[];

    final reportsResult = await guardRemote(
      () => _recentReports(corridor),
      what: 'load crowd reports',
    );
    final reports = reportsResult.valueOrNull ?? const <StopCrowdReport>[];

    return Success(
      StopsReport(
        stops: stops,
        estimates: _estimator.estimateAll(reports),
        fetchedAt: DateTime.now(),
        reportsFailure: reportsResult.failureOrNull,
      ),
    );
  }

  Future<List<StopCrowdReport>> _recentReports(RouteCorridor corridor) async {
    final now = DateTime.now();
    final docs = await queryReportsByCells(
      _firestore,
      collection: AppConstants.stopCrowdReportsCollection,
      cells: corridor.reportCells(),
      since: now.subtract(AppConstants.crowdReportWindow),
    );

    final reports = <StopCrowdReport>[];
    for (final doc in docs) {
      final data = doc.data();
      final report = ReportParsers.crowdReport(
        data,
        timestampOr(data['createdAt'], now),
      );
      if (report != null) reports.add(report);
    }
    return reports;
  }

  /// One report per user per stop: the document id is `<uid>_<stopId>`, so a
  /// newer report simply replaces the user's previous one. That also limits
  /// spam without storing the user id inside the document.
  Future<Result<void>> submitReport({
    required String userId,
    required BusStop stop,
    required CrowdLevel level,
  }) async {
    try {
      await _firestore
          .collection(AppConstants.stopCrowdReportsCollection)
          .doc('${userId}_${stop.id}')
          .set({
        'stopId': stop.id,
        'level': level.name,
        'cellId': RouteMath.cellId(stop.location),
        'createdAt': FieldValue.serverTimestamp(),
        'expireAt':
            Timestamp.fromDate(DateTime.now().add(const Duration(hours: 6))),
      });
      return const Success(null);
    } catch (e) {
      return ResultFailure(DatabaseFailure('Could not submit your report: $e'));
    }
  }
}
