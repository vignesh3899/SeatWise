import '../core/constants.dart';
import '../core/exceptions.dart';
import '../core/route_math.dart';
import '../core/ttl_cache.dart';
import '../models/attraction.dart';
import '../models/bus_stop.dart';
import '../models/emergency_facility.dart';
import '../models/geo_coord.dart';
import '../models/route_alert.dart';
import 'api_client.dart';
import 'overpass_parsers.dart';

/// Client for the OpenStreetMap Overpass API (free, no key).
///
/// One place for all Overpass traffic: responses are cached for
/// [AppConstants.overpassCacheTtl], identical in-flight queries are shared, a
/// busy primary server is retried once, and a public mirror is tried when the
/// primary fails. Note that every result is *map data*: it can be outdated or
/// incomplete and is never presented as real-time.
class OverpassService {
  OverpassService(this._client)
      : _cache = TtlCache<String, List<dynamic>>(
          ttl: AppConstants.overpassCacheTtl,
          maxEntries: 24,
        );

  final ApiClient _client;
  final TtlCache<String, List<dynamic>> _cache;

  static const Duration _queryTimeout = Duration(seconds: 60);

  /// OSM tags we treat as "scenic" or worth looking at from a bus window.
  static const List<String> _scenicKeys = [
    'tourism~"^(viewpoint|attraction|artwork|museum|gallery|zoo|theme_park)\$"',
    'natural~"^(peak|beach|water|waterfall|bay|cliff|volcano)\$"',
    'historic~"^(castle|monument|ruins|memorial|fort|archaeological_site)\$"',
    'leisure~"^(park|nature_reserve|garden)\$"',
    'waterway~"^(waterfall)\$"',
  ];

  // --- Core request ------------------------------------------------------------

  Future<List<dynamic>> _elements(String query) {
    return _cache.getOrLoad(query, () async {
      dynamic json;
      try {
        json = await _client.postForm(
          Uri.parse(AppConstants.overpassBaseUrl),
          {'data': query},
          timeout: _queryTimeout,
          retries: 1,
        );
      } on ApiException {
        json = await _client.postForm(
          Uri.parse(AppConstants.overpassFallbackUrl),
          {'data': query},
          timeout: _queryTimeout,
        );
      }

      if (json is! Map<String, dynamic>) {
        throw ParseException('Unexpected Overpass response.');
      }
      final elements = json['elements'];
      final list = elements is List<dynamic> ? elements : const <dynamic>[];

      // Overpass reports server-side failures as a 200 with a "remark".
      final remark = json['remark'];
      if (list.isEmpty && remark is String && remark.toLowerCase().contains('error')) {
        throw ApiException('Overpass: $remark');
      }
      return list;
    });
  }

  // --- Attractions (existing behaviour, now cached) ---------------------------

  /// Returns attractions within the bounding box (south, west, north, east).
  Future<List<Attraction>> findAttractions({
    required double south,
    required double west,
    required double north,
    required double east,
  }) async {
    final bbox = '$south,$west,$north,$east';
    final clauses =
        _scenicKeys.map((k) => 'node[$k]($bbox);way[$k]($bbox);').join('\n');

    final query = '''
[out:json][timeout:25];
(
$clauses
);
out center 200;
''';

    final elements = await _elements(query);

    final result = <Attraction>[];
    for (final el in elements) {
      final e = el as Map<String, dynamic>;
      final tags = e['tags'] as Map<String, dynamic>?;
      if (tags == null) continue;

      final name = tags['name'] as String?;
      if (name == null || name.isEmpty) continue;

      final coord = _coordOf(e);
      if (coord == null) continue;

      result.add(
        Attraction(
          name: name,
          location: coord,
          category: _categoryOf(tags),
          prominence: _prominenceOf(tags),
        ),
      );
    }
    return result;
  }

  // --- Phase 2 corridor queries -----------------------------------------------

  /// Hospitals, police stations and 24/7 pharmacies / clinics / fuel / food near
  /// the route.
  Future<List<EmergencyFacility>> findEmergencyFacilities(
    RouteCorridor corridor, {
    double radiusMeters = AppConstants.emergencyRadiusMeters,
  }) async {
    final around = corridor.overpassAround(radiusMeters);
    final query = '''
[out:json][timeout:50];
(
  nwr["amenity"~"^(hospital|police)\$"]($around);
  nwr["amenity"~"^(clinic|pharmacy|fuel|restaurant|cafe|fast_food)\$"]["opening_hours"="24/7"]($around);
);
out meta center 600;
''';
    return OverpassParsers.facilities(await _elements(query), corridor);
  }

  /// Bus stops within [AppConstants.busStopCorridorMeters] of the route.
  Future<List<BusStop>> findBusStops(RouteCorridor corridor) async {
    final around = corridor.overpassAround(AppConstants.busStopCorridorMeters);
    final query = '''
[out:json][timeout:50];
(
  node["highway"="bus_stop"]($around);
  nwr["public_transport"="platform"]["bus"="yes"]($around);
);
out center 500;
''';
    return OverpassParsers.busStops(await _elements(query), corridor);
  }

  /// Roadworks, closures and mapped hazards on the route (map data only).
  Future<List<RouteAlert>> findRoadAlerts(RouteCorridor corridor) async {
    final around = corridor.overpassAround(AppConstants.alertCorridorMeters);
    final query = '''
[out:json][timeout:50];
(
  way["highway"="construction"]($around);
  way["highway"~"^(motorway|trunk|primary|secondary|tertiary)\$"]["access"="no"]($around);
  way["highway"~"^(motorway|trunk|primary|secondary|tertiary)\$"]["motor_vehicle"="no"]($around);
  nwr["hazard"]($around);
);
out meta center 300;
''';
    return OverpassParsers.osmAlerts(await _elements(query), corridor);
  }

  // --- Attraction helpers ------------------------------------------------------

  GeoCoord? _coordOf(Map<String, dynamic> e) {
    if (e['lat'] != null && e['lon'] != null) {
      return GeoCoord(
        lat: (e['lat'] as num).toDouble(),
        lng: (e['lon'] as num).toDouble(),
      );
    }
    final center = e['center'] as Map<String, dynamic>?;
    if (center != null) {
      return GeoCoord(
        lat: (center['lat'] as num).toDouble(),
        lng: (center['lon'] as num).toDouble(),
      );
    }
    return null;
  }

  String _categoryOf(Map<String, dynamic> tags) {
    for (final key in ['tourism', 'natural', 'historic', 'leisure', 'waterway']) {
      if (tags[key] != null) return tags[key] as String;
    }
    return 'attraction';
  }

  /// Heuristic 0..5 prominence score from OSM metadata (not a review rating).
  /// Named landmarks with a Wikidata/Wikipedia link or a higher-tier category
  /// score higher.
  double _prominenceOf(Map<String, dynamic> tags) {
    var score = 2.5;
    if (tags['wikidata'] != null || tags['wikipedia'] != null) score += 1.2;
    final category = _categoryOf(tags);
    const premium = {'viewpoint', 'waterfall', 'peak', 'castle', 'beach'};
    if (premium.contains(category)) score += 0.8;
    if (tags['tourism'] == 'attraction') score += 0.3;
    return score.clamp(0.0, 5.0);
  }
}
