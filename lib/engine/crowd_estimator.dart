import 'dart:math' as math;

import '../core/constants.dart';
import '../models/bus_stop.dart';

/// Turns recent community crowd reports into a Low / Medium / High level.
///
/// Reports lose weight with age (half-life [halfLifeMinutes]) and are ignored
/// after [window]. With no recent reports the result has no level: SeatWise
/// does not guess.
class CrowdEstimator {
  const CrowdEstimator({
    this.window = AppConstants.crowdReportWindow,
    this.halfLifeMinutes = AppConstants.crowdHalfLifeMinutes,
    this.minReports = AppConstants.crowdMinIndependentReports,
  });

  final Duration window;
  final double halfLifeMinutes;

  /// A level is shown only when at least this many INDEPENDENT reports exist.
  /// Each report document comes from a different traveller (the server allows
  /// one per user per stop), so the count is a count of people.
  final int minReports;

  StopCrowdEstimate estimate(
    String stopId,
    Iterable<StopCrowdReport> reports, {
    DateTime? now,
  }) {
    final t = now ?? DateTime.now();
    var weightSum = 0.0;
    var valueSum = 0.0;
    var count = 0;
    DateTime? latest;

    for (final r in reports) {
      if (r.stopId != stopId) continue;
      final age = t.difference(r.createdAt);
      if (age > window) continue;
      // Ignore timestamps from the future (device clock skew).
      if (age.inMinutes < -5) continue;

      final minutes = math.max(0.0, age.inSeconds / 60.0);
      final weight = math.pow(0.5, minutes / halfLifeMinutes).toDouble();
      weightSum += weight;
      valueSum += weight * r.level.weight;
      count++;
      if (latest == null || r.createdAt.isAfter(latest)) latest = r.createdAt;
    }

    if (count == 0 || weightSum <= 0) {
      return StopCrowdEstimate(stopId: stopId);
    }
    if (count < minReports) {
      // Not enough independent reports to call a level. Say how many exist.
      return StopCrowdEstimate(
        stopId: stopId,
        reportCount: count,
        lastUpdated: latest,
      );
    }

    final mean = valueSum / weightSum;
    final level = mean < 1.67
        ? CrowdLevel.low
        : (mean < 2.34 ? CrowdLevel.medium : CrowdLevel.high);

    return StopCrowdEstimate(
      stopId: stopId,
      level: level,
      reportCount: count,
      lastUpdated: latest,
    );
  }

  /// One estimate per stop id that appears in [reports].
  Map<String, StopCrowdEstimate> estimateAll(
    Iterable<StopCrowdReport> reports, {
    DateTime? now,
  }) {
    final ids = reports.map((r) => r.stopId).toSet();
    return {for (final id in ids) id: estimate(id, reports, now: now)};
  }
}
