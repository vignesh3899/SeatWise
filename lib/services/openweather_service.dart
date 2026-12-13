import '../config/env.dart';
import '../core/constants.dart';
import '../core/exceptions.dart';
import '../core/ttl_cache.dart';
import '../engine/forecast_selector.dart';
import '../models/geo_coord.dart';
import '../models/weather_point.dart';
import 'api_client.dart';
import 'server_proxy.dart';

/// Weather from OpenWeather's free APIs.
///
/// For the moment a bus reaches a point on the route:
///  * soon (within ~90 min): the live observation;
///  * later, up to ~5 days: the 3-hourly FORECAST slot nearest that time;
///  * further ahead: nothing. SeatWise does not pretend to know.
///
/// Release builds use the Cloud Functions proxy; debug builds may use a
/// build-time key. Responses are cached per ~1 km.
class OpenWeatherService {
  OpenWeatherService(this._client, {ServerProxy? proxy})
      : _proxy = proxy,
        _current = TtlCache<String, WeatherPoint>(
          ttl: AppConstants.weatherCacheTtl,
          maxEntries: 48,
        ),
        _forecast = TtlCache<String, Map<String, dynamic>>(
          ttl: AppConstants.forecastCacheTtl,
          maxEntries: 24,
        );

  final ApiClient _client;
  final ServerProxy? _proxy;
  final TtlCache<String, WeatherPoint> _current;
  final TtlCache<String, Map<String, dynamic>> _forecast;

  static String _cell(GeoCoord c) =>
      '${c.lat.toStringAsFixed(2)},${c.lng.toStringAsFixed(2)}';

  void _ensureAvailable() {
    if (!Env.weatherAvailable) {
      throw ApiException('Weather is not configured. See guide.txt.');
    }
  }

  Future<Map<String, dynamic>> _fetch(String kind, GeoCoord coord) async {
    final proxy = _proxy;
    if (Env.useServerProxy && proxy != null) {
      return proxy.call('weatherProxy', {
        'lat': coord.lat,
        'lng': coord.lng,
        'mode': kind == 'forecast' ? 'forecast' : 'current',
      });
    }
    final uri = Uri.parse('${AppConstants.openWeatherBaseUrl}/$kind').replace(
      queryParameters: {
        'lat': coord.lat.toString(),
        'lon': coord.lng.toString(),
        'units': 'metric',
        'appid': Env.openWeatherApiKey,
      },
    );
    return (await _client.getJson(uri)) as Map<String, dynamic>;
  }

  /// Current weather at [coord] (cached ~10 minutes).
  Future<WeatherPoint> getWeatherAt(GeoCoord coord) async {
    _ensureAvailable();
    return _current.getOrLoad(_cell(coord), () async {
      final json = await _fetch('weather', coord);
      return WeatherPoint.fromOpenWeatherJson(json);
    });
  }

  /// Weather for when the bus reaches [coord] at [when], or null when that is
  /// beyond the forecast horizon or no forecast slot is near.
  Future<WeatherPoint?> getWeatherFor(
    GeoCoord coord,
    DateTime when, {
    DateTime? now,
  }) async {
    _ensureAvailable();
    switch (ForecastSelector.lookupFor(now ?? DateTime.now(), when)) {
      case WeatherLookup.current:
        return getWeatherAt(coord);
      case WeatherLookup.forecast:
        final json = await _forecast.getOrLoad(
          _cell(coord),
          () => _fetch('forecast', coord),
        );
        return ForecastSelector.pick(json, when);
      case WeatherLookup.unavailable:
        return null;
    }
  }
}
