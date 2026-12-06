import 'package:equatable/equatable.dart';

import 'data_source.dart';
import 'geo_coord.dart';

enum AlertType {
  closure('Road closure'),
  construction('Roadworks'),
  accident('Accident'),
  hazard('Hazard'),
  flooding('Flooding'),
  poorRoad('Poor road surface'),
  poorLighting('Poor lighting'),
  breakdown('Vehicle breakdown'),
  other('Other');

  const AlertType(this.label);
  final String label;

  /// Types a user may pick when submitting a community report.
  static const List<AlertType> reportable = [
    accident,
    closure,
    hazard,
    flooding,
    poorRoad,
    poorLighting,
    breakdown,
    other,
  ];
}

enum AlertSeverity {
  low('Low'),
  medium('Medium'),
  high('High');

  const AlertSeverity(this.label);
  final String label;
}

/// A road incident, closure or disruption near the route.
class RouteAlert extends Equatable {
  const RouteAlert({
    required this.id,
    required this.type,
    required this.severity,
    required this.title,
    required this.location,
    required this.source,
    required this.distanceFromRouteMeters,
    required this.distanceAlongRouteMeters,
    this.description = '',
    this.reportedAt,
  });

  final String id;
  final AlertType type;
  final AlertSeverity severity;
  final String title;
  final String description;
  final GeoCoord location;
  final DataSource source;
  final double distanceFromRouteMeters;
  final double distanceAlongRouteMeters;

  /// Community reports: when the report was submitted.
  /// OpenStreetMap items: when the map object was last edited. That is NOT
  /// when the incident happened, so the UI labels the two differently.
  final DateTime? reportedAt;

  bool get isCommunityReport => source == DataSource.communityReports;

  @override
  List<Object?> get props => [id, type, severity, location, reportedAt];
}
