import 'dart:math' as math;

import '../core/constants.dart';
import '../core/geo.dart';
import '../core/route_math.dart';
import '../models/geo_coord.dart';
import '../models/live_journey.dart';

/// Turns raw GPS fixes into route progress, ETA and arrival / off-route state.
///
/// Pure Dart so it can be unit-tested without a device. The ETA is an estimate:
/// remaining distance divided by a blend of the smoothed GPS speed and the
/// route's planned average speed, never below [minSpeedMetersPerSecond].
class JourneyTracker {
  JourneyTracker({
    required List<GeoCoord> polyline,
    required double plannedDurationSeconds,
    this.arrivalRadiusMeters = AppConstants.arrivalRadiusMeters,
    this.offRouteMeters = AppConstants.offRouteMeters,
    this.offRouteConfirmations = 2,
    this.minSpeedMetersPerSecond = 3.0,
  })  : assert(polyline.length >= 2, 'a route needs at least two points'),
        _pts = polyline,
        _cum = RouteMath.cumulativeDistances(polyline) {
    totalMeters = _cum.last;
    _plannedSpeed = plannedDurationSeconds > 0
        ? totalMeters / plannedDurationSeconds
        : 11.0; // about 40 km/h
  }

  final double arrivalRadiusMeters;
  final double offRouteMeters;
  final int offRouteConfirmations;
  final double minSpeedMetersPerSecond;

  final List<GeoCoord> _pts;
  final List<double> _cum;

  late final double totalMeters;
  late final double _plannedSpeed;

  DateTime? _firstFixTime;
  double _firstAlong = 0;
  int? _lastSegment;
  double _lastAlong = 0;
  double? _speedEma;
  int _offRouteCount = 0;
  bool _arrived = false;

  bool get hasArrived => _arrived;

  JourneyProgress update({
    required GeoCoord position,
    required DateTime time,
    double? speedMetersPerSecond,
  }) {
    final hit = _snap(position);
    _firstFixTime ??= time;

    var along = hit.alongMeters;
    // Ignore small backwards jumps caused by GPS jitter.
    if (along < _lastAlong && _lastAlong - along < 200) along = _lastAlong;
    if (_lastSegment == null) _firstAlong = along;
    _lastAlong = along;
    _lastSegment = hit.segmentIndex;

    if (hit.offMeters > offRouteMeters) {
      _offRouteCount++;
    } else {
      _offRouteCount = 0;
    }
    final isOffRoute = _offRouteCount >= offRouteConfirmations;

    if (speedMetersPerSecond != null && speedMetersPerSecond >= 1.5) {
      final s = speedMetersPerSecond;
      _speedEma = _speedEma == null ? s : 0.25 * s + 0.75 * _speedEma!;
    }

    final remaining = math.max(0.0, totalMeters - along);
    final toDestination = Geo.distanceMeters(position, _pts.last);
    if (remaining <= arrivalRadiusMeters ||
        toDestination <= arrivalRadiusMeters) {
      _arrived = true;
    }

    // Best available speed, from most to least informative: the pace over the
    // whole journey so far (it includes real-world stops), then recent GPS
    // speed blended with the plan, then the plan alone.
    final elapsed = time.difference(_firstFixTime!).inSeconds;
    final covered = along - _firstAlong;
    double speed;
    EtaBasis basis;
    if (elapsed >= 300 && covered >= 1500) {
      final overall = covered / elapsed;
      speed = 0.6 * overall + 0.4 * (_speedEma ?? overall);
      basis = EtaBasis.journeyPace;
    } else if (_speedEma != null) {
      speed = 0.5 * _speedEma! + 0.5 * _plannedSpeed;
      basis = EtaBasis.recentSpeed;
    } else {
      speed = _plannedSpeed;
      basis = EtaBasis.planned;
    }
    final effectiveSpeed = math.max(minSpeedMetersPerSecond, speed);
    final remainingDuration = _arrived
        ? Duration.zero
        : Duration(seconds: (remaining / effectiveSpeed).round());

    return JourneyProgress(
      position: position,
      fixTime: time,
      distanceAlongMeters: _arrived ? totalMeters : along,
      totalMeters: totalMeters,
      offRouteMeters: hit.offMeters,
      isOffRoute: isOffRoute,
      estimatedArrival: time.add(remainingDuration),
      remainingDuration: remainingDuration,
      hasArrived: _arrived,
      speedMetersPerSecond: _speedEma,
      etaBasis: basis,
    );
  }

  PolylineHit _snap(GeoCoord position) {
    final last = _lastSegment;
    if (last == null) return RouteMath.project(_pts, _cum, position);

    // Search a window around the last known segment first (cheap, and avoids
    // jumping to a distant part of a looping route).
    final windowed = RouteMath.project(
      _pts,
      _cum,
      position,
      start: math.max(0, last - 10),
      end: math.min(_pts.length - 1, last + 300),
    );
    if (windowed.offMeters <= offRouteMeters * 1.5) return windowed;

    final global = RouteMath.project(_pts, _cum, position);
    return global.offMeters < windowed.offMeters ? global : windowed;
  }
}
