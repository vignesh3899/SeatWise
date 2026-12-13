import 'package:cloud_functions/cloud_functions.dart' as cf;

import '../config/env.dart';
import '../core/constants.dart';
import '../core/route_math.dart';
import '../core/exceptions.dart';
import '../core/failure.dart';
import '../core/result.dart';
import '../engine/route_sampler.dart';
import '../engine/seat_engine.dart';
import '../models/attraction.dart';
import '../models/geo_coord.dart';
import '../models/route_data.dart';
import '../models/seat_recommendation.dart';
import '../models/weather_point.dart';
import '../services/connectivity_service.dart';
import '../services/openroute_service.dart';
import '../services/openweather_service.dart';
import '../services/overpass_service.dart';
import '../utils/background.dart';
import '../utils/logger.dart';

/// The route plus the recommendation computed for it. The map and timeline
/// screens need the polyline, which is not part of [SeatRecommendation].
class RecommendationBundle {
  const RecommendationBundle({
    required this.route,
    required this.recommendation,
  });

  final RouteData route;
  final SeatRecommendation recommendation;
}

/// Parameters for a recommendation request.
class RecommendationRequest {
  const RecommendationRequest({
    required this.origin,
    required this.destination,
    required this.departure,
    this.preferShade = true,
  });

  final GeoCoord origin;
  final GeoCoord destination;
  final DateTime departure;
  final bool preferShade;
}

/// Orchestrates the full recommendation pipeline. When [Env.useCloudEngine] is
/// on and the network is reachable it defers to the Cloud Function; otherwise it
/// runs the identical on-device [SeatEngine]. Sub-requests (weather, attractions)
/// fail soft so a partial data source never blocks a recommendation.
class RecommendationRepository {
  RecommendationRepository({
    required OpenRouteService routeService,
    required OpenWeatherService weatherService,
    required OverpassService overpassService,
    required ConnectivityService connectivity,
    RouteSampler sampler = const RouteSampler(),
    SeatEngine engine = const SeatEngine(),
    cf.FirebaseFunctions? functions,
  })  : _routeService = routeService,
        _weatherService = weatherService,
        _overpassService = overpassService,
        _connectivity = connectivity,
        _sampler = sampler,
        _engine = engine,
        _functions = functions;

  final OpenRouteService _routeService;
  final OpenWeatherService _weatherService;
  final OverpassService _overpassService;
  final ConnectivityService _connectivity;
  final RouteSampler _sampler;
  final SeatEngine _engine;
  final cf.FirebaseFunctions? _functions;

  Future<Result<RecommendationBundle>> recommend(
    RecommendationRequest request,
  ) async {
    if (!await _connectivity.isOnline) {
      return const ResultFailure(NetworkFailure());
    }

    // 1. Route is required for everything else.
    final RouteData route;
    try {
      route = await _routeService.getRoute(
        origin: request.origin,
        destination: request.destination,
      );
    } on ApiException catch (e) {
      return ResultFailure(
        ApiFailure(
          e.statusCode == 401
              ? 'OpenRouteService rejected the API key. Check your .env.'
              : 'Could not fetch a route: ${e.message}',
          statusCode: e.statusCode,
        ),
      );
    } catch (e) {
      return ResultFailure(UnexpectedFailure('Routing failed: $e'));
    }

    if (Env.useCloudEngine) {
      final cloud = await _tryCloud(request);
      if (cloud != null) {
        return Success(
          RecommendationBundle(route: route, recommendation: cloud),
        );
      }
      Log.d('Cloud engine unavailable; falling back to on-device engine.');
    }

    // 2. Gather context (fail soft). Weather and attractions are independent,
    // so they are fetched at the same time instead of one after the other.
    final context = await Future.wait<Object>([
      _fetchWeather(route, request.departure),
      _fetchAttractions(route),
    ]);
    final weather = context[0] as List<WeatherPoint>;
    final attractions = context[1] as List<Attraction>;

    // 3. Run the deterministic engine (on a background isolate).
    final recommendation = await runRecommendation(
      sampler: _sampler,
      engine: _engine,
      route: route,
      departure: request.departure,
      weather: weather,
      attractions: attractions,
      preferShade: request.preferShade,
    );

    return Success(
      RecommendationBundle(route: route, recommendation: recommendation),
    );
  }

  /// Weather for the moment the bus reaches 4 points spread by DISTANCE: a live
  /// reading soon, the forecast later, nothing (never a guess) beyond the
  /// forecast horizon. Each point fails soft on its own.
  Future<List<WeatherPoint>> _fetchWeather(
    RouteData route,
    DateTime departure,
  ) async {
    final cum = RouteMath.cumulativeDistances(route.polyline);
    if (route.polyline.length < 2 || cum.last <= 0) return const [];
    final total = cum.last;
    final now = DateTime.now();
    const count = 4;

    final results = await Future.wait([
      for (var i = 0; i < count; i++)
        () async {
          final fraction = i / (count - 1);
          final point =
              RouteMath.pointAtDistance(route.polyline, cum, total * fraction);
          final arrival = departure.add(
            Duration(
              milliseconds: (route.durationSeconds * fraction * 1000).round(),
            ),
          );
          try {
            return await _weatherService.getWeatherFor(
              point,
              arrival,
              now: now,
            );
          } catch (e) {
            Log.d('Weather lookup failed for a point (skipping it): $e');
            return null;
          }
        }(),
    ]);
    return results.whereType<WeatherPoint>().toList();
  }

  Future<List<Attraction>> _fetchAttractions(RouteData route) async {
    try {
      final bbox = _sampler.boundingBox(route.polyline);
      return await _overpassService.findAttractions(
        south: bbox.south,
        west: bbox.west,
        north: bbox.north,
        east: bbox.east,
      );
    } catch (e) {
      Log.d('Attraction lookup failed (continuing without it): $e');
      return const [];
    }
  }

  /// Evenly spaced sample coordinates along a polyline (including both ends).
  Future<SeatRecommendation?> _tryCloud(RecommendationRequest request) async {
    try {
      final functions = _functions ?? cf.FirebaseFunctions.instance;
      final callable = functions.httpsCallable(AppConstants.recommendFunction);
      final response = await callable.call<Map<String, dynamic>>({
        'origin': request.origin.toJson(),
        'destination': request.destination.toJson(),
        'departureIso': request.departure.toUtc().toIso8601String(),
        'preferShade': request.preferShade,
      });
      return SeatRecommendation.fromJson(
        Map<String, dynamic>.from(response.data),
      );
    } catch (e) {
      Log.d('Cloud function call failed: $e');
      return null;
    }
  }
}
