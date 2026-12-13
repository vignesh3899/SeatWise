import 'dart:convert';
import 'dart:developer';

import 'package:flutter/foundation.dart';

import '../core/route_math.dart';
import '../engine/route_analyzer.dart';
import '../engine/route_sampler.dart';
import '../engine/seat_engine.dart';
import '../models/attraction.dart';
import '../models/geo_coord.dart';
import '../models/route_data.dart';
import '../models/route_profile.dart';
import '../models/seat_recommendation.dart';
import '../models/weather_point.dart';

/// Heavy, CPU-bound route work runs on a background isolate (via `compute`)
/// so a long route (thousands of points) never freezes the UI. Each job is
/// also recorded on the Flutter timeline, so DevTools > Performance shows how
/// long it took (see docs/PERFORMANCE_TESTING.md).

/// Runs [body] as a named timeline task visible in Flutter DevTools.
Future<T> traced<T>(String name, Future<T> Function() body) async {
  final task = TimelineTask()..start(name);
  try {
    return await body();
  } finally {
    task.finish();
  }
}

/// Bodies larger than this are decoded off the UI thread.
const int _backgroundJsonThreshold = 64 * 1024;

dynamic _decodeJson(String body) => jsonDecode(body);

/// `jsonDecode`, moved to a background isolate for large responses (a long
/// route is several hundred KB of JSON).
Future<dynamic> decodeJson(String body) {
  if (body.length < _backgroundJsonThreshold) {
    return Future<dynamic>.value(jsonDecode(body));
  }
  return traced('json.decode', () => compute(_decodeJson, body));
}

RouteCorridor _buildCorridor(List<GeoCoord> polyline) =>
    RouteCorridor.fromPolyline(polyline);

/// Simplifies a route for corridor queries (Douglas-Peucker over thousands of
/// points) away from the UI thread.
Future<RouteCorridor> buildCorridor(List<GeoCoord> polyline) {
  if (polyline.length < 400) {
    return Future<RouteCorridor>.value(RouteCorridor.fromPolyline(polyline));
  }
  return traced('route.corridor', () => compute(_buildCorridor, polyline));
}

class _AnalyzeJob {
  const _AnalyzeJob({
    required this.polyline,
    required this.distanceMeters,
    required this.durationSeconds,
    required this.departure,
    required this.weather,
  });

  final List<GeoCoord> polyline;
  final double distanceMeters;
  final double durationSeconds;
  final DateTime departure;
  final List<WeatherPoint> weather;
}

RouteProfile _analyze(_AnalyzeJob j) => const RouteAnalyzer().analyze(
      polyline: j.polyline,
      distanceMeters: j.distanceMeters,
      durationSeconds: j.durationSeconds,
      departure: j.departure,
      weather: j.weather,
    );

/// Curves, sun and night analysis of a route, off the UI thread.
Future<RouteProfile> analyzeRoute({
  required List<GeoCoord> polyline,
  required double distanceMeters,
  required double durationSeconds,
  required DateTime departure,
  required List<WeatherPoint> weather,
}) {
  return traced(
    'route.analyze',
    () => compute(
      _analyze,
      _AnalyzeJob(
        polyline: polyline,
        distanceMeters: distanceMeters,
        durationSeconds: durationSeconds,
        departure: departure,
        weather: weather,
      ),
    ),
  );
}

class _EngineJob {
  const _EngineJob({
    required this.sampler,
    required this.engine,
    required this.route,
    required this.departure,
    required this.weather,
    required this.attractions,
    required this.preferShade,
  });

  final RouteSampler sampler;
  final SeatEngine engine;
  final RouteData route;
  final DateTime departure;
  final List<WeatherPoint> weather;
  final List<Attraction> attractions;
  final bool preferShade;
}

SeatRecommendation _runEngine(_EngineJob j) => j.engine.recommend(
      RecommendationInput(
        segments: j.sampler.sample(j.route),
        departure: j.departure,
        weatherSamples: j.weather,
        attractions: j.attractions,
        distanceMeters: j.route.distanceMeters,
        durationSeconds: j.route.durationSeconds,
        preferShade: j.preferShade,
      ),
    );

/// Samples the route and runs the recommendation engine off the UI thread.
Future<SeatRecommendation> runRecommendation({
  required RouteSampler sampler,
  required SeatEngine engine,
  required RouteData route,
  required DateTime departure,
  required List<WeatherPoint> weather,
  required List<Attraction> attractions,
  required bool preferShade,
}) {
  return traced(
    'engine.recommend',
    () => compute(
      _runEngine,
      _EngineJob(
        sampler: sampler,
        engine: engine,
        route: route,
        departure: departure,
        weather: weather,
        attractions: attractions,
        preferShade: preferShade,
      ),
    ),
  );
}
