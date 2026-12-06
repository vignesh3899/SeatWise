import 'package:equatable/equatable.dart';

import 'geo_coord.dart';
import 'seat_recommendation.dart';

/// Everything the Phase 2 features need to know about the selected route.
/// Built from the planner flow or from a saved journey.
class RouteContext extends Equatable {
  const RouteContext({
    required this.title,
    required this.origin,
    required this.destination,
    required this.departure,
    required this.polyline,
    required this.distanceMeters,
    required this.durationSeconds,
    required this.recommendation,
  });

  final String title;
  final GeoCoord origin;
  final GeoCoord destination;
  final DateTime departure;

  /// Driven path. May hold only origin and destination for a saved journey
  /// until the full route is fetched again.
  final List<GeoCoord> polyline;
  final double distanceMeters;
  final double durationSeconds;
  final SeatRecommendation recommendation;

  /// A detailed polyline (not just the two end points).
  bool get hasFullRoute => polyline.length > 2;

  RouteContext copyWith({
    List<GeoCoord>? polyline,
    double? distanceMeters,
    double? durationSeconds,
  }) {
    return RouteContext(
      title: title,
      origin: origin,
      destination: destination,
      departure: departure,
      polyline: polyline ?? this.polyline,
      distanceMeters: distanceMeters ?? this.distanceMeters,
      durationSeconds: durationSeconds ?? this.durationSeconds,
      recommendation: recommendation,
    );
  }

  // Provider-family key: cheap, and stable for the same journey.
  @override
  List<Object?> get props => [
        origin,
        destination,
        departure.millisecondsSinceEpoch,
        polyline.length,
        distanceMeters.round(),
      ];
}
