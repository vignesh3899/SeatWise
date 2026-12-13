import 'package:equatable/equatable.dart';

import 'geo_coord.dart';

/// Estimated mobile coverage at a point. These are inferred from how many
/// cell-tower records exist nearby; they are not signal measurements.
///
/// [noRecords] (the database lists NO towers) is deliberately different from
/// [possiblyWeak] (a few towers) and [noData] (the lookup itself failed):
/// an unmapped area may have excellent or no coverage, and we cannot tell.
enum CoverageLevel {
  likelyGood('Likely good'),
  likelyFair('Likely fair'),
  possiblyWeak('Possibly weak'),
  noRecords('No tower records'),
  noData('Lookup failed');

  const CoverageLevel(this.label);
  final String label;
}

class CoverageSample extends Equatable {
  const CoverageSample({
    required this.location,
    required this.distanceAlongRouteMeters,
    required this.towerCount,
    required this.level,
  });

  final GeoCoord location;
  final double distanceAlongRouteMeters;

  /// Towers on record in the search box; null if the lookup failed.
  final int? towerCount;
  final CoverageLevel level;

  @override
  List<Object?> get props => [location, towerCount, level];
}

/// A stretch of the route (in km from the start) with a given coverage level.
class WeakStretch extends Equatable {
  const WeakStretch({required this.startKm, required this.endKm});

  final double startKm;
  final double endKm;

  @override
  List<Object?> get props => [startKm, endKm];
}

class CoverageReport extends Equatable {
  const CoverageReport({
    required this.samples,
    required this.generatedAt,
    required this.failedLookups,
  });

  final List<CoverageSample> samples;
  final DateTime generatedAt;

  /// How many sample points could not be looked up (API error / rate limit).
  final int failedLookups;

  bool get hasAnyData => samples.any((s) => s.level != CoverageLevel.noData);

  @override
  List<Object?> get props => [samples, generatedAt, failedLookups];
}
