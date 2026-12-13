import 'package:equatable/equatable.dart';

import 'geo_coord.dart';

enum CrowdLevel {
  low('Low', 1),
  medium('Medium', 2),
  high('High', 3);

  const CrowdLevel(this.label, this.weight);
  final String label;
  final int weight;
}

/// A bus stop on or beside the route (OpenStreetMap `highway=bus_stop`).
class BusStop extends Equatable {
  const BusStop({
    required this.id,
    required this.name,
    required this.location,
    required this.distanceAlongRouteMeters,
  });

  final String id;
  final String name;
  final GeoCoord location;
  final double distanceAlongRouteMeters;

  @override
  List<Object?> get props => [id, name, location];
}

/// One passenger-submitted crowd observation at a stop.
class StopCrowdReport extends Equatable {
  const StopCrowdReport({
    required this.stopId,
    required this.level,
    required this.createdAt,
  });

  final String stopId;
  final CrowdLevel level;
  final DateTime createdAt;

  @override
  List<Object?> get props => [stopId, level, createdAt];
}

/// Crowd level for one stop, computed only from recent community reports.
/// [level] is null when there are no recent reports: SeatWise never invents a
/// value in that case.
class StopCrowdEstimate extends Equatable {
  const StopCrowdEstimate({
    required this.stopId,
    this.level,
    this.reportCount = 0,
    this.lastUpdated,
  });

  final String stopId;
  final CrowdLevel? level;
  final int reportCount;
  final DateTime? lastUpdated;

  bool get hasData => level != null;

  /// Some reports exist but too few (or too old) to call a level.
  bool get needsMoreReports => level == null && reportCount > 0;

  @override
  List<Object?> get props => [stopId, level, reportCount, lastUpdated];
}
