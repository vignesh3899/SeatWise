import '../config/env.dart';
import '../core/constants.dart';
import '../core/exceptions.dart';
import '../core/ttl_cache.dart';
import '../models/geo_coord.dart';
import '../models/route_data.dart';
import 'api_client.dart';
import 'server_proxy.dart';

/// Routing through OpenRouteService Directions v2.
///
/// Release builds go through the Cloud Functions proxy (no key on the phone);
/// debug builds may call the API directly with a build-time key. Identical
/// routes are cached for [AppConstants.routeCacheTtl], so re-planning the same
/// trip makes no network call. The API key is never logged.
class OpenRouteService {
  OpenRouteService(this._client, {ServerProxy? proxy})
      : _proxy = proxy,
        _cache = TtlCache<String, RouteData>(
          ttl: AppConstants.routeCacheTtl,
          maxEntries: 16,
        );

  final ApiClient _client;
  final ServerProxy? _proxy;
  final TtlCache<String, RouteData> _cache;

  Future<RouteData> getRoute({
    required GeoCoord origin,
    required GeoCoord destination,
    String profile = 'driving-car',
  }) async {
    if (!Env.routingAvailable) {
      throw ApiException('Routing is not configured. See guide.txt.');
    }
    // ~11 m resolution: the same trip hits the cache, a different one does not.
    String r(double v) => v.toStringAsFixed(4);
    final key =
        '$profile|${r(origin.lat)},${r(origin.lng)}|${r(destination.lat)},${r(destination.lng)}';
    return _cache.getOrLoad(key, () => _fetch(origin, destination, profile));
  }

  Future<RouteData> _fetch(
    GeoCoord origin,
    GeoCoord destination,
    String profile,
  ) async {
    final proxy = _proxy;
    if (Env.useServerProxy && proxy != null) {
      final json = await proxy.call('orsRoute', {
        'origin': {'lat': origin.lat, 'lng': origin.lng},
        'destination': {'lat': destination.lat, 'lng': destination.lng},
        'profile': profile,
      });
      return RouteData.fromOrsJson(json);
    }

    final uri = Uri.parse(
      '${AppConstants.orsBaseUrl}/v2/directions/$profile/geojson',
    );
    final json = await _client.postJson(
      uri,
      headers: {
        'Authorization': Env.openRouteApiKey,
        'Accept': 'application/json, application/geo+json',
      },
      body: {
        'coordinates': [
          [origin.lng, origin.lat],
          [destination.lng, destination.lat],
        ],
        'instructions': false,
        'elevation': false,
      },
      timeout: const Duration(seconds: 30),
    );
    return RouteData.fromOrsJson(json as Map<String, dynamic>);
  }
}
