import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/exceptions.dart';
import '../core/failure.dart';
import '../core/result.dart';
import '../models/coverage.dart';
import '../models/emergency_facility.dart';
import '../models/route_context.dart';
import '../models/route_profile.dart';
import '../repositories/crowd_repository.dart';
import '../repositories/safety_repository.dart';
import 'feature_providers.dart';
import 'providers.dart';

/// Unwraps a [Result]; a failure is thrown so `AsyncValue` carries it as an
/// error the screens already know how to render.
T _unwrap<T>(Result<T> result) => result.when(
      onSuccess: (value) => value,
      onFailure: (failure) => throw failure,
    );

/// A saved journey only stores its two end points. This fetches the full route
/// again (one routing call) the first time a Phase 2 screen needs it.
final resolvedRouteProvider = FutureProvider.autoDispose
    .family<RouteContext, RouteContext>((ref, route) async {
  if (route.hasFullRoute) return route;
  try {
    final data = await ref.watch(openRouteServiceProvider).getRoute(
          origin: route.origin,
          destination: route.destination,
        );
    return route.copyWith(
      polyline: data.polyline,
      distanceMeters: data.distanceMeters,
      durationSeconds: data.durationSeconds,
    );
  } on ApiException catch (e) {
    throw ApiFailure(
      'Could not load the route: ${e.message}',
      statusCode: e.statusCode,
    );
  }
});

/// Curves, sun and night facts for the seat advisor and night-safety banner.
final routeProfileProvider = FutureProvider.autoDispose
    .family<RouteProfile, RouteContext>((ref, route) async {
  final resolved = await ref.watch(resolvedRouteProvider(route).future);
  return ref.watch(routeAnalyzerProvider).analyze(
        polyline: resolved.polyline,
        distanceMeters: resolved.distanceMeters,
        durationSeconds: resolved.durationSeconds,
        departure: resolved.departure,
        weather: resolved.recommendation.weatherSamples,
      );
});

/// Feature 1: hospitals, police and 24/7 facilities near the route.
final emergencyFacilitiesProvider = FutureProvider.autoDispose
    .family<List<EmergencyFacility>, RouteContext>((ref, route) async {
  final resolved = await ref.watch(resolvedRouteProvider(route).future);
  return _unwrap(
    await ref.watch(emergencyRepositoryProvider).findAlongRoute(resolved),
  );
});

/// Feature 2: closures, roadworks and community reports.
final routeAlertsProvider = FutureProvider.autoDispose
    .family<AlertsReport, RouteContext>((ref, route) async {
  final resolved = await ref.watch(resolvedRouteProvider(route).future);
  return _unwrap(
    await ref.watch(safetyRepositoryProvider).alertsAlongRoute(resolved),
  );
});

/// Feature 3: bus stops and community crowd levels.
final busStopsProvider = FutureProvider.autoDispose
    .family<StopsReport, RouteContext>((ref, route) async {
  final resolved = await ref.watch(resolvedRouteProvider(route).future);
  return _unwrap(await ref.watch(crowdRepositoryProvider).loadStops(resolved));
});

/// Feature 5: estimated coverage along the route.
final coverageProvider = FutureProvider.autoDispose
    .family<CoverageReport, RouteContext>((ref, route) async {
  final resolved = await ref.watch(resolvedRouteProvider(route).future);
  return _unwrap(
    await ref.watch(coverageRepositoryProvider).estimate(resolved),
  );
});
