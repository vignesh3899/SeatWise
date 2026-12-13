import '../core/constants.dart';
import '../core/route_math.dart';
import '../models/bus_stop.dart';
import '../models/data_source.dart';
import '../models/geo_coord.dart';
import '../models/route_alert.dart';

/// Maps community-report Firestore documents to models. Reports come from other
/// users, so every field is treated as untrusted: unknown values are dropped
/// rather than guessed. Pure Dart; `createdAt` is converted by the caller.
class ReportParsers {
  ReportParsers._();

  /// Longest note kept from a report.
  static const int maxNoteLength = 140;

  /// Reports further than this from the route are ignored.
  static const double maxOffRouteMeters = 3000;

  static RouteAlert? communityAlert(
    String docId,
    Map<String, dynamic> data,
    DateTime createdAt,
    RouteCorridor corridor,
  ) {
    final type = AlertType.values.asNameMap()[data['type']];
    final lat = data['lat'];
    final lng = data['lng'];
    if (type == null || lat is! num || lng is! num) return null;

    final coord = GeoCoord(lat: lat.toDouble(), lng: lng.toDouble());
    final hit = corridor.locate(coord);
    if (hit.offMeters > maxOffRouteMeters) return null;

    final severity = AlertSeverity.values.asNameMap()[data['severity']] ??
        AlertSeverity.medium;
    // Reports flagged by several travellers are hidden.
    final flags = data['flagCount'];
    if (flags is num && flags >= AppConstants.reportHideFlagCount) return null;
    final note = data['note'];
    final text = note is String ? note.trim() : '';

    return RouteAlert(
      id: 'c_$docId',
      type: type,
      severity: severity,
      title: type.label,
      description:
          text.length > maxNoteLength ? text.substring(0, maxNoteLength) : text,
      location: coord,
      source: DataSource.communityReports,
      distanceFromRouteMeters: hit.offMeters,
      distanceAlongRouteMeters: hit.alongMeters,
      reportedAt: createdAt,
    );
  }

  static StopCrowdReport? crowdReport(
    Map<String, dynamic> data,
    DateTime createdAt,
  ) {
    final stopId = data['stopId'];
    final level = CrowdLevel.values.asNameMap()[data['level']];
    if (stopId is! String || stopId.isEmpty || level == null) return null;
    return StopCrowdReport(stopId: stopId, level: level, createdAt: createdAt);
  }
}
