import '../core/route_math.dart';
import '../models/bus_stop.dart';
import '../models/data_source.dart';
import '../models/emergency_facility.dart';
import '../models/geo_coord.dart';
import '../models/route_alert.dart';

/// Converts raw Overpass `elements` into Phase 2 models.
///
/// Kept free of any I/O so it can be unit-tested against sample responses.
class OverpassParsers {
  OverpassParsers._();

  static const _majorRoads = {
    'motorway',
    'trunk',
    'primary',
    'secondary',
    'tertiary',
  };

  // --- Emergency facilities ----------------------------------------------------

  static List<EmergencyFacility> facilities(
    List<dynamic> elements,
    RouteCorridor corridor,
  ) {
    final seen = <String>{};
    final result = <EmergencyFacility>[];

    for (final raw in elements) {
      if (raw is! Map<String, dynamic>) continue;
      final tags = _tags(raw);
      if (tags == null) continue;
      final type = _facilityType(tags['amenity']);
      final coord = _coord(raw);
      final id = _id(raw);
      if (type == null || coord == null || id == null) continue;
      if (!seen.add(id)) continue;

      final hours = _clean(tags['opening_hours']);
      final hit = corridor.locate(coord);

      result.add(
        EmergencyFacility(
          id: id,
          name: _clean(tags['name']) ??
              _clean(tags['name:en']) ??
              'Unnamed ${type.label.toLowerCase()}',
          type: type,
          location: coord,
          distanceFromRouteMeters: hit.offMeters,
          distanceAlongRouteMeters: hit.alongMeters,
          phone: _clean(tags['phone']) ?? _clean(tags['contact:phone']),
          openingHours: hours,
          is24h: hours == '24/7',
          hasEmergencyDepartment: switch (_clean(tags['emergency'])) {
            'yes' => true,
            'no' => false,
            _ => null,
          },
          address: _address(tags),
          lastEditedAt: DateTime.tryParse(_clean(raw['timestamp']) ?? ''),
          lastCheckedOn: DateTime.tryParse(
            _clean(tags['check_date']) ?? _clean(tags['survey:date']) ?? '',
          ),
        ),
      );
    }

    result.sort((a, b) {
      final byAlong =
          a.distanceAlongRouteMeters.compareTo(b.distanceAlongRouteMeters);
      return byAlong != 0 ? byAlong : a.name.compareTo(b.name);
    });
    return result;
  }

  static FacilityType? _facilityType(Object? amenity) => switch (amenity) {
        'hospital' => FacilityType.hospital,
        'police' => FacilityType.police,
        'clinic' => FacilityType.clinic,
        'pharmacy' => FacilityType.pharmacy,
        'fuel' => FacilityType.fuel,
        'restaurant' || 'cafe' || 'fast_food' => FacilityType.foodAndDrink,
        _ => null,
      };

  // --- Bus stops ---------------------------------------------------------------

  static List<BusStop> busStops(
    List<dynamic> elements,
    RouteCorridor corridor,
  ) {
    final seen = <String>{};
    final result = <BusStop>[];

    for (final raw in elements) {
      if (raw is! Map<String, dynamic>) continue;
      final tags = _tags(raw);
      final coord = _coord(raw);
      final id = _id(raw);
      if (tags == null || coord == null || id == null) continue;
      if (!seen.add(id)) continue;

      final hit = corridor.locate(coord);
      result.add(
        BusStop(
          id: id,
          name: _clean(tags['name']) ??
              _clean(tags['name:en']) ??
              'Unnamed bus stop',
          location: coord,
          distanceAlongRouteMeters: hit.alongMeters,
        ),
      );
    }

    result.sort(
      (a, b) =>
          a.distanceAlongRouteMeters.compareTo(b.distanceAlongRouteMeters),
    );
    return result;
  }

  // --- Road closures / roadworks / hazards (map data) -------------------------

  static List<RouteAlert> osmAlerts(
    List<dynamic> elements,
    RouteCorridor corridor,
  ) {
    final seen = <String>{};
    final result = <RouteAlert>[];

    for (final raw in elements) {
      if (raw is! Map<String, dynamic>) continue;
      final tags = _tags(raw);
      final coord = _coord(raw);
      final id = _id(raw);
      if (tags == null || coord == null || id == null) continue;
      if (!seen.add(id)) continue;

      final classified = _classifyAlert(tags);
      if (classified == null) continue;

      final hit = corridor.locate(coord);
      final name = _clean(tags['name']);
      result.add(
        RouteAlert(
          id: id,
          type: classified.type,
          severity: classified.severity,
          title: name == null ? classified.title : '${classified.title}: $name',
          description: classified.description,
          location: coord,
          source: DataSource.openStreetMap,
          distanceFromRouteMeters: hit.offMeters,
          distanceAlongRouteMeters: hit.alongMeters,
          reportedAt: DateTime.tryParse(_clean(raw['timestamp']) ?? ''),
        ),
      );
    }

    result.sort((a, b) {
      final bySeverity = b.severity.index.compareTo(a.severity.index);
      return bySeverity != 0
          ? bySeverity
          : a.distanceAlongRouteMeters.compareTo(b.distanceAlongRouteMeters);
    });
    return result;
  }

  static ({
    AlertType type,
    AlertSeverity severity,
    String title,
    String description
  })? _classifyAlert(Map<String, dynamic> tags) {
    final highway = _clean(tags['highway']);
    final hazard = _clean(tags['hazard']);

    if (highway == 'construction') {
      final kind = _clean(tags['construction']);
      final major = kind != null && _majorRoads.contains(kind);
      final opening = _clean(tags['opening_date']);
      return (
        type: AlertType.construction,
        severity: major ? AlertSeverity.medium : AlertSeverity.low,
        title: 'Road under construction',
        description: [
          if (kind != null) 'Planned road type: $kind.',
          if (opening != null) 'Expected opening: $opening.',
          'Marked as under construction in OpenStreetMap; it may already be finished.',
        ].join(' '),
      );
    }

    if (highway != null &&
        _majorRoads.contains(highway) &&
        (tags['access'] == 'no' || tags['motor_vehicle'] == 'no')) {
      return (
        type: AlertType.closure,
        severity: AlertSeverity.high,
        title: 'Road closed to motor vehicles',
        description:
            'Tagged as closed in OpenStreetMap. It may be permanent, temporary or outdated.',
      );
    }

    if (hazard != null) {
      return (
        type: AlertType.hazard,
        severity: AlertSeverity.medium,
        title: 'Hazard: ${hazard.replaceAll('_', ' ')}',
        description: 'A road hazard mapped in OpenStreetMap.',
      );
    }
    return null;
  }

  // --- Shared helpers ----------------------------------------------------------

  static Map<String, dynamic>? _tags(Map<String, dynamic> el) {
    final t = el['tags'];
    return t is Map<String, dynamic> ? t : null;
  }

  static String? _id(Map<String, dynamic> el) {
    final type = el['type'];
    final id = el['id'];
    if (type is! String || id is! num || type.isEmpty) return null;
    return '${type[0]}${id.toInt()}';
  }

  static GeoCoord? _coord(Map<String, dynamic> el) {
    final lat = el['lat'];
    final lon = el['lon'];
    if (lat is num && lon is num) {
      return GeoCoord(lat: lat.toDouble(), lng: lon.toDouble());
    }
    final center = el['center'];
    if (center is Map<String, dynamic>) {
      final cl = center['lat'];
      final cn = center['lon'];
      if (cl is num && cn is num) {
        return GeoCoord(lat: cl.toDouble(), lng: cn.toDouble());
      }
    }
    return null;
  }

  static String? _clean(Object? v) {
    if (v is! String) return null;
    final t = v.trim();
    return t.isEmpty ? null : t;
  }

  static String? _address(Map<String, dynamic> tags) {
    final parts = [
      _clean(tags['addr:housename']),
      _clean(tags['addr:street']),
      _clean(tags['addr:suburb']) ?? _clean(tags['addr:city']),
    ].whereType<String>().toList();
    return parts.isEmpty ? null : parts.join(', ');
  }
}
