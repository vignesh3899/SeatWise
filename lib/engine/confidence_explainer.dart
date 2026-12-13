import '../core/constants.dart';
import '../models/seat_recommendation.dart';
import '../models/weather_point.dart';

enum Reliability {
  high('High'),
  medium('Medium'),
  low('Low');

  const Reliability(this.label);
  final String label;
}

/// One reason the recommendation is more or less reliable.
class ConfidenceFactor {
  const ConfidenceFactor({
    required this.label,
    required this.level,
    required this.detail,
  });

  final String label;
  final Reliability level;
  final String detail;
}

class RecommendationConfidence {
  const RecommendationConfidence({
    required this.overall,
    required this.factors,
  });

  final Reliability overall;
  final List<ConfidenceFactor> factors;
}

/// Explains HOW reliable a recommendation is and why, so the app never shows
/// a confident answer built on thin data. Pure and unit-tested.
class ConfidenceExplainer {
  const ConfidenceExplainer();

  RecommendationConfidence explain(SeatRecommendation rec) {
    final gap = (rec.leftScores.total - rec.rightScores.total).abs();
    final sideFactor = gap >= 12
        ? ConfidenceFactor(
            label: 'Difference between sides',
            level: Reliability.high,
            detail: 'The two sides differ clearly (${gap.round()} points).',
          )
        : gap >= AppConstants.tieThreshold
            ? ConfidenceFactor(
                label: 'Difference between sides',
                level: Reliability.medium,
                detail: 'The sides are fairly close (${gap.round()} points).',
              )
            : const ConfidenceFactor(
                label: 'Difference between sides',
                level: Reliability.low,
                detail: 'The sides are nearly equal, so either is fine.',
              );

    final samples = rec.weatherSamples;
    final ConfidenceFactor weatherFactor;
    if (samples.isEmpty) {
      weatherFactor = const ConfidenceFactor(
        label: 'Weather data',
        level: Reliability.low,
        detail: 'No weather was available, so clear skies were assumed.',
      );
    } else if (samples.every((w) => w.source == WeatherSource.forecast)) {
      weatherFactor = const ConfidenceFactor(
        label: 'Weather data',
        level: Reliability.high,
        detail: 'Forecast for the time you reach each point.',
      );
    } else {
      weatherFactor = const ConfidenceFactor(
        label: 'Weather data',
        level: Reliability.medium,
        detail: 'Current conditions near departure; they may change on the way.',
      );
    }

    final sights = rec.attractions.length;
    final sceneryFactor = sights >= 5
        ? ConfidenceFactor(
            label: 'Scenery data',
            level: Reliability.high,
            detail: '$sights notable places found near the route.',
          )
        : sights >= 1
            ? ConfidenceFactor(
                label: 'Scenery data',
                level: Reliability.medium,
                detail: 'Only $sights notable place${sights == 1 ? '' : 's'} found; '
                    'OpenStreetMap may be incomplete here.',
              )
            : const ConfidenceFactor(
                label: 'Scenery data',
                level: Reliability.low,
                detail: 'No notable places found, so scenery did not affect the result.',
              );

    const timingFactor = ConfidenceFactor(
      label: 'Timing',
      level: Reliability.medium,
      detail: 'Arrival times use typical driving time and do not include live '
          'traffic, so real timing can shift the sun position.',
    );

    final factors = [sideFactor, weatherFactor, sceneryFactor, timingFactor];
    var overall = rec.confidence >= 0.7
        ? Reliability.high
        : rec.confidence >= 0.4
            ? Reliability.medium
            : Reliability.low;
    // Thin weather data caps how sure we can be about the sun's effect.
    if (weatherFactor.level == Reliability.low && overall == Reliability.high) {
      overall = Reliability.medium;
    }
    return RecommendationConfidence(overall: overall, factors: factors);
  }
}
