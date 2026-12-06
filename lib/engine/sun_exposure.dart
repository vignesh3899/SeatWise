import 'dart:math' as math;

import '../core/geo.dart';
import '../models/route_segment.dart';
import '../models/weather_point.dart';
import 'sun_calculator.dart';

/// How much direct sun lands on each side of the vehicle over a trip.
///
/// Extracted from `SeatEngine` so the seat advisor and route analysis reuse the
/// exact same physics instead of keeping a second copy of it.
class SunExposure {
  const SunExposure({
    required this.leftLoad,
    required this.rightLoad,
    required this.daylightWeight,
    required this.totalWeight,
    required this.sunOnRightWeight,
    required this.nightWeight,
    this.firstDarkSeconds,
    this.lastDarkSeconds,
  });

  /// Relative sun load on the left / right side (arbitrary units).
  final double leftLoad;
  final double rightLoad;

  /// Route length weighted by how high the sun is (0 at night).
  final double daylightWeight;

  /// Total route length weight (metres).
  final double totalWeight;

  /// Route length (metres) where the sun falls on the right side.
  final double sunOnRightWeight;

  /// Route length (metres) travelled with the sun below the horizon.
  final double nightWeight;

  /// Seconds after departure of the first / last segment travelled in the dark.
  final double? firstDarkSeconds;
  final double? lastDarkSeconds;

  double get totalLoad => leftLoad + rightLoad;
}

class SunExposureCalculator {
  SunExposureCalculator._();

  /// Weather sample that applies to segment [index] of [count].
  static WeatherPoint? weatherForIndex(
    List<WeatherPoint> samples,
    int index,
    int count,
  ) {
    if (samples.isEmpty) return null;
    final fraction = count > 1 ? index / (count - 1) : 0.0;
    final sampleIndex =
        (fraction * (samples.length - 1)).round().clamp(0, samples.length - 1);
    return samples[sampleIndex];
  }

  static SunExposure compute({
    required List<RouteSegment> segments,
    required DateTime departure,
    required List<WeatherPoint> weatherSamples,
  }) {
    var leftLoad = 0.0;
    var rightLoad = 0.0;
    var daylightWeight = 0.0;
    var totalWeight = 0.0;
    var sunOnRightWeight = 0.0;
    var nightWeight = 0.0;
    double? firstDark;
    double? lastDark;

    for (var i = 0; i < segments.length; i++) {
      final seg = segments[i];
      final weight = math.max(seg.lengthMeters, 1.0);
      totalWeight += weight;

      final time =
          departure.add(Duration(seconds: seg.cumulativeSeconds.round()));
      final sun = SunCalculator.position(time.toUtc(), seg.midpoint);

      if (!sun.isDaylight) {
        nightWeight += weight;
        firstDark ??= seg.cumulativeSeconds;
        lastDark = seg.cumulativeSeconds;
        continue;
      }

      final weather = weatherForIndex(weatherSamples, i, segments.length);
      final clearness = weather?.clearness ?? 0.8;

      final altitudeRadians = sun.altitudeDegrees * math.pi / 180.0;
      final illumination = math.max(0.0, math.sin(altitudeRadians));
      final laterality = math.cos(altitudeRadians).abs();

      final relativeAngle = Geo.normalizeSignedDegrees(
        sun.azimuthDegrees - seg.headingDegrees,
      );
      final perpendicular = math.sin(relativeAngle * math.pi / 180.0).abs();

      final load = weight *
          illumination *
          (0.35 + 0.65 * laterality) *
          perpendicular *
          clearness;

      daylightWeight += weight * illumination;

      final side = Geo.sideOfHeading(seg.headingDegrees, sun.azimuthDegrees);
      if (side > 0) {
        rightLoad += load;
        sunOnRightWeight += weight;
      } else if (side < 0) {
        leftLoad += load;
      }
    }

    return SunExposure(
      leftLoad: leftLoad,
      rightLoad: rightLoad,
      daylightWeight: daylightWeight,
      totalWeight: totalWeight,
      sunOnRightWeight: sunOnRightWeight,
      nightWeight: nightWeight,
      firstDarkSeconds: firstDark,
      lastDarkSeconds: lastDark,
    );
  }
}
