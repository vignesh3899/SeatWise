import '../config/env.dart';
import '../core/constants.dart';
import '../core/exceptions.dart';
import '../models/geo_coord.dart';
import '../models/route_data.dart';
import 'api_client.dart';

/// Client for OpenRouteService Directions v2 (free API key required).
///
/// Goes through the shared [ApiClient] (timeouts, User-Agent, error mapping).
/// Nothing sensitive is ever logged: the API key stays in the Authorization
/// header only.
class OpenRouteService {
  OpenRouteService(this._client);

  final ApiClient _client;

  Future<RouteData> getRoute({
    required GeoCoord origin,
    required GeoCoord destination,
    String profile = 'driving-car',
  }) async {
    if (!Env.hasRoutingKey) {
      throw ApiException('OpenRouteService API key is not configured.');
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
