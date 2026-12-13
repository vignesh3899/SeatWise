import '../models/weather_point.dart';

/// How to obtain weather for a moment in time.
enum WeatherLookup {
  /// Close to now: a live observation is representative.
  current,

  /// A future time inside the forecast horizon: use the 3-hourly forecast.
  forecast,

  /// Too far ahead for the free forecast: do not guess.
  unavailable,
}

/// Picks the right OpenWeather forecast slot for a point on a route and the
/// time the bus is expected to be there. Pure, so it is unit-tested.
class ForecastSelector {
  ForecastSelector._();

  /// Within this lead time a live observation is used.
  static const Duration currentWindow = Duration(minutes: 90);

  /// The free 5-day forecast covers roughly this far ahead.
  static const Duration horizon = Duration(days: 4, hours: 21);

  /// Forecast slots are 3 hours apart; a slot further than this is not "near".
  static const Duration maxGap = Duration(hours: 3);

  static WeatherLookup lookupFor(DateTime now, DateTime target) {
    final lead = target.difference(now);
    if (lead <= currentWindow) return WeatherLookup.current;
    if (lead <= horizon) return WeatherLookup.forecast;
    return WeatherLookup.unavailable;
  }

  /// Nearest forecast slot to [target], or null if none is within [maxGap].
  static WeatherPoint? pick(Map<String, dynamic> json, DateTime target) {
    final list = json['list'];
    if (list is! List) return null;

    final targetUtc = target.toUtc();
    Map<String, dynamic>? best;
    DateTime? bestTime;
    var bestGap = const Duration(days: 9999);

    for (final entry in list) {
      if (entry is! Map<String, dynamic>) continue;
      final dt = entry['dt'];
      if (dt is! num) continue;
      final time = DateTime.fromMillisecondsSinceEpoch(dt.toInt() * 1000, isUtc: true);
      final gap = time.difference(targetUtc).abs();
      if (gap < bestGap) {
        best = entry;
        bestTime = time;
        bestGap = gap;
      }
    }
    if (best == null || bestTime == null || bestGap > maxGap) return null;

    final weatherList = best['weather'];
    final weather = (weatherList is List && weatherList.isNotEmpty && weatherList.first is Map<String, dynamic>)
        ? weatherList.first as Map<String, dynamic>
        : const <String, dynamic>{};
    final main = best['main'] is Map<String, dynamic> ? best['main'] as Map<String, dynamic> : const <String, dynamic>{};
    final clouds = best['clouds'] is Map<String, dynamic> ? best['clouds'] as Map<String, dynamic> : const <String, dynamic>{};
    final rain = best['rain'] is Map<String, dynamic> ? best['rain'] as Map<String, dynamic> : const <String, dynamic>{};

    return WeatherPoint(
      temperatureC: (main['temp'] as num?)?.toDouble() ?? 0,
      cloudPercent: (clouds['all'] as num?)?.toDouble() ?? 0,
      condition: weather['main'] as String? ?? 'Unknown',
      description: weather['description'] as String? ?? '',
      icon: weather['icon'] as String? ?? '01d',
      // Forecast rain is reported per 3 hours.
      rainMmPerHour: ((rain['3h'] as num?)?.toDouble() ?? 0) / 3.0,
      source: WeatherSource.forecast,
      forecastAt: bestTime,
    );
  }
}
