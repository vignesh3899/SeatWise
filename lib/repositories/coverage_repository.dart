import '../core/constants.dart';
import '../core/failure.dart';
import '../core/result.dart';
import '../engine/coverage_estimator.dart';
import '../models/coverage.dart';
import '../models/route_context.dart';
import '../services/connectivity_service.dart';
import '../services/opencellid_service.dart';

/// Estimates mobile coverage along a route from OpenCelliD tower records.
class CoverageRepository {
  CoverageRepository({
    required OpenCellIdService service,
    required ConnectivityService connectivity,
    CoverageEstimator estimator = const CoverageEstimator(),
  })  : _service = service,
        _connectivity = connectivity,
        _estimator = estimator;

  final OpenCellIdService _service;
  final ConnectivityService _connectivity;
  final CoverageEstimator _estimator;

  /// False until `OPENCELLID_API_KEY` is set in `.env`.
  bool get isConfigured => _service.isConfigured;

  CoverageEstimator get estimator => _estimator;

  Future<Result<CoverageReport>> estimate(RouteContext route) async {
    if (!await _connectivity.isOnline) {
      return const ResultFailure(NetworkFailure());
    }

    final points = _estimator.samplePoints(
      route.polyline,
      AppConstants.coverageSamplePoints,
    );
    if (points.isEmpty) {
      return const ResultFailure(
        EngineFailure('This route is too short to analyse.'),
      );
    }

    Object? lastError;
    final counts = await Future.wait([
      for (final p in points)
        _service.countTowersAround(p.point).then<int?>((c) => c).catchError(
          (Object e) {
            lastError = e;
            return null;
          },
        ),
    ]);

    final failed = counts.where((c) => c == null).length;
    if (failed == counts.length) {
      return ResultFailure(
        ApiFailure('Could not read OpenCelliD data. ${lastError ?? ''}'.trim()),
      );
    }

    final samples = [
      for (var i = 0; i < points.length; i++)
        CoverageSample(
          location: points[i].point,
          distanceAlongRouteMeters: points[i].alongMeters,
          towerCount: counts[i],
          level: _estimator.classify(counts[i]),
        ),
    ];

    return Success(
      CoverageReport(
        samples: samples,
        generatedAt: DateTime.now(),
        failedLookups: failed,
      ),
    );
  }
}
