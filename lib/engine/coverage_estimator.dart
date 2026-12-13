import '../core/route_math.dart';
import '../models/coverage.dart';
import '../models/geo_coord.dart';

/// Converts cell-tower record counts into a rough coverage estimate.
///
/// The thresholds are deliberately crude. OpenCelliD is a crowd-sourced
/// database that is incomplete in rural areas, so "few towers on record" means
/// "possibly weak", never "no signal".
class CoverageEstimator {
  const CoverageEstimator({
    this.goodAtLeast = 10,
    this.fairAtLeast = 3,
  });

  final int goodAtLeast;
  final int fairAtLeast;

  CoverageLevel classify(int? towerCount) {
    if (towerCount == null) return CoverageLevel.noData;
    if (towerCount >= goodAtLeast) return CoverageLevel.likelyGood;
    if (towerCount >= fairAtLeast) return CoverageLevel.likelyFair;
    if (towerCount == 0) return CoverageLevel.noRecords;
    return CoverageLevel.possiblyWeak;
  }

  /// Evenly spaced sample points (both ends included) with their distance
  /// along the route.
  List<({GeoCoord point, double alongMeters})> samplePoints(
    List<GeoCoord> polyline,
    int count,
  ) {
    if (polyline.length < 2 || count < 2) return const [];
    final total = RouteMath.length(polyline);
    if (total <= 0) return const [];
    final cum = RouteMath.cumulativeDistances(polyline);
    return [
      for (var i = 0; i < count; i++)
        (
          point:
              RouteMath.pointAtDistance(polyline, cum, total * i / (count - 1)),
          alongMeters: total * i / (count - 1),
        ),
    ];
  }

  /// Merges consecutive "possibly weak" samples into stretches. Each sample
  /// covers the half-way points to its neighbours.
  List<WeakStretch> weakStretches(
    List<CoverageSample> samples,
    double routeLengthMeters,
  ) =>
      stretchesOf(samples, routeLengthMeters, CoverageLevel.possiblyWeak);

  /// Stretches where the tower database has no records at all (unmapped).
  List<WeakStretch> unmappedStretches(
    List<CoverageSample> samples,
    double routeLengthMeters,
  ) =>
      stretchesOf(samples, routeLengthMeters, CoverageLevel.noRecords);

  /// Merges consecutive samples of [level] into stretches.
  List<WeakStretch> stretchesOf(
    List<CoverageSample> samples,
    double routeLengthMeters,
    CoverageLevel level,
  ) {
    final stretches = <WeakStretch>[];
    double? runStart;
    double? runEnd;

    for (var i = 0; i < samples.length; i++) {
      final s = samples[i];
      final start = i == 0
          ? 0.0
          : (samples[i - 1].distanceAlongRouteMeters +
                  s.distanceAlongRouteMeters) /
              2;
      final end = i == samples.length - 1
          ? routeLengthMeters
          : (s.distanceAlongRouteMeters +
                  samples[i + 1].distanceAlongRouteMeters) /
              2;

      if (s.level == level) {
        runStart ??= start;
        runEnd = end;
      } else if (runStart != null && runEnd != null) {
        stretches
            .add(WeakStretch(startKm: runStart / 1000, endKm: runEnd / 1000));
        runStart = null;
        runEnd = null;
      }
    }
    if (runStart != null && runEnd != null) {
      stretches
          .add(WeakStretch(startKm: runStart / 1000, endKm: runEnd / 1000));
    }
    return stretches;
  }
}
