import '../core/geo.dart';
import '../core/route_math.dart';
import '../models/geo_coord.dart';
import '../models/route_data.dart';
import '../models/route_profile.dart';
import '../models/weather_point.dart';
import 'route_sampler.dart';
import 'sun_exposure.dart';

/// Measures how winding a polyline is.
class CurveStats {
  const CurveStats({required this.turnDegreesPerKm, required this.sharpCurves});

  final double turnDegreesPerKm;
  final int sharpCurves;
}

/// Turns a route polyline into a [RouteProfile]: curviness, sun on each side and
/// how much of the trip happens after dark. Pure and deterministic.
class RouteAnalyzer {
  const RouteAnalyzer({this.sampler = const RouteSampler()});

  final RouteSampler sampler;

  RouteProfile analyze({
    required List<GeoCoord> polyline,
    required double distanceMeters,
    required double durationSeconds,
    required DateTime departure,
    List<WeatherPoint> weather = const [],
  }) {
    final length =
        distanceMeters > 0 ? distanceMeters : RouteMath.length(polyline);

    final segments = sampler.sample(
      RouteData(
        polyline: polyline,
        distanceMeters: length,
        durationSeconds: durationSeconds,
      ),
    );

    final exposure = SunExposureCalculator.compute(
      segments: segments,
      departure: departure,
      weatherSamples: weather,
    );

    final curves = measureCurves(polyline);

    final totalLoad = exposure.totalLoad;
    final leftShare = totalLoad > 1e-6 ? exposure.leftLoad / totalLoad : 0.5;
    final sunStrength = exposure.totalWeight > 0
        ? (exposure.daylightWeight / exposure.totalWeight).clamp(0.0, 1.0)
        : 0.0;
    final nightFraction = exposure.totalWeight > 0
        ? (exposure.nightWeight / exposure.totalWeight).clamp(0.0, 1.0)
        : 0.0;

    DateTime? at(double? seconds) => seconds == null
        ? null
        : departure.add(Duration(seconds: seconds.round()));

    return RouteProfile(
      distanceMeters: length,
      durationSeconds: durationSeconds,
      turnDegreesPerKm: curves.turnDegreesPerKm,
      sharpCurveCount: curves.sharpCurves,
      curviness: classify(curves.turnDegreesPerKm),
      leftSunShare: leftShare,
      rightSunShare: 1.0 - leftShare,
      sunStrength: sunStrength,
      nightFraction: nightFraction,
      firstDarkAt: at(exposure.firstDarkSeconds),
      lastDarkAt: at(exposure.lastDarkSeconds),
    );
  }

  static Curviness classify(double turnDegreesPerKm) {
    if (turnDegreesPerKm < 20) return Curviness.gentle;
    if (turnDegreesPerKm < 60) return Curviness.moderate;
    return Curviness.winding;
  }

  /// Resamples the route every [spacingMeters] and totals the heading changes.
  /// Changes under 2 degrees are ignored as digitising noise. A "sharp curve"
  /// is a turn of 40+ degrees within three consecutive samples.
  static CurveStats measureCurves(
    List<GeoCoord> polyline, {
    double spacingMeters = 100,
  }) {
    final pts = RouteMath.resample(polyline, spacingMeters);
    if (pts.length < 4) {
      return const CurveStats(turnDegreesPerKm: 0, sharpCurves: 0);
    }

    final headings = <double>[
      for (var i = 0; i < pts.length - 1; i++)
        Geo.bearingDegrees(pts[i], pts[i + 1]),
    ];

    var total = 0.0;
    for (var i = 0; i < headings.length - 1; i++) {
      final d = Geo.normalizeSignedDegrees(headings[i + 1] - headings[i]).abs();
      if (d >= 2) total += d;
    }

    var sharp = 0;
    var i = 0;
    while (i + 3 < headings.length) {
      final turn =
          Geo.normalizeSignedDegrees(headings[i + 3] - headings[i]).abs();
      if (turn >= 40) {
        sharp++;
        i += 3;
      } else {
        i++;
      }
    }

    final km = RouteMath.length(pts) / 1000.0;
    return CurveStats(
      turnDegreesPerKm: km > 0 ? total / km : 0,
      sharpCurves: sharp,
    );
  }
}
