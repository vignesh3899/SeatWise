import 'package:flutter_test/flutter_test.dart';
import 'package:seatwise/core/route_math.dart';
import 'package:seatwise/models/data_source.dart';
import 'package:seatwise/models/emergency_facility.dart';
import 'package:seatwise/models/geo_coord.dart';
import 'package:seatwise/models/route_alert.dart';
import 'package:seatwise/services/opencellid_parser.dart';
import 'package:seatwise/services/overpass_parsers.dart';

/// 100 km eastbound route along the equator.
RouteCorridor _corridor() => RouteCorridor.fromPolyline([
      for (var i = 0; i <= 100; i++) GeoCoord(lat: 0, lng: i * 0.009),
    ]);

void main() {
  final corridor = _corridor();

  group('facilities', () {
    final elements = <dynamic>[
      {
        'type': 'node',
        'id': 1,
        'lat': 0.005,
        'lon': 0.45,
        'tags': {
          'amenity': 'hospital',
          'name': 'City Hospital',
          'emergency': 'yes',
          'phone': '+91 80 1234 5678',
          'opening_hours': '24/7',
          'addr:street': 'MG Road',
          'addr:city': 'Tumakuru',
        },
      },
      {
        'type': 'way',
        'id': 2,
        'center': {'lat': -0.01, 'lon': 0.2},
        'tags': {'amenity': 'police', 'name': 'Highway Police Station'},
      },
      {
        'type': 'node',
        'id': 3,
        'lat': 0.0,
        'lon': 0.7,
        'tags': {'amenity': 'fuel', 'opening_hours': '24/7'},
      },
      {
        'type': 'node',
        'id': 3,
        'lat': 0.0,
        'lon': 0.7,
        'tags': {'amenity': 'fuel', 'opening_hours': '24/7'},
      },
      {
        'type': 'node',
        'id': 4,
        'lat': 0.0,
        'lon': 0.3,
        'tags': {'amenity': 'bank'},
      },
      {
        'type': 'node',
        'id': 5,
        'tags': {'amenity': 'hospital'},
      },
      'garbage',
    ];

    test('parses types, tags and ignores junk and duplicates', () {
      final list = OverpassParsers.facilities(elements, corridor);
      expect(list.length, 3);
      final hospital = list.firstWhere((f) => f.type == FacilityType.hospital);
      expect(hospital.id, 'n1');
      expect(hospital.name, 'City Hospital');
      expect(hospital.phone, '+91 80 1234 5678');
      expect(hospital.is24h, isTrue);
      expect(hospital.hasEmergencyDepartment, isTrue);
      expect(hospital.address, 'MG Road, Tumakuru');
    });

    test('way elements use their centre point', () {
      final police = OverpassParsers.facilities(elements, corridor)
          .firstWhere((f) => f.type == FacilityType.police);
      expect(police.id, 'w2');
      expect(police.location.lng, 0.2);
    });

    test('missing data stays null instead of being invented', () {
      final fuel = OverpassParsers.facilities(elements, corridor)
          .firstWhere((f) => f.type == FacilityType.fuel);
      expect(fuel.phone, isNull);
      expect(fuel.hasEmergencyDepartment, isNull);
      expect(fuel.name, 'Unnamed fuel station');
    });

    test('results are ordered along the route with sensible distances', () {
      final list = OverpassParsers.facilities(elements, corridor);
      final along = list.map((f) => f.distanceAlongRouteMeters).toList();
      expect([...along]..sort(), along);
      final police = list.firstWhere((f) => f.type == FacilityType.police);
      expect(police.distanceAlongRouteMeters, closeTo(22200, 800));
      expect(police.distanceFromRouteMeters, closeTo(1100, 100));
    });
  });

  group('bus stops', () {
    test('parses stops, names fall back, ordered along route', () {
      final stops = OverpassParsers.busStops(
        [
          {
            'type': 'node',
            'id': 11,
            'lat': 0.0,
            'lon': 0.6,
            'tags': {'highway': 'bus_stop', 'name': 'Far Stop'},
          },
          {
            'type': 'node',
            'id': 10,
            'lat': 0.0,
            'lon': 0.1,
            'tags': {'highway': 'bus_stop'},
          },
        ],
        corridor,
      );
      expect(stops.map((s) => s.id).toList(), ['n10', 'n11']);
      expect(stops.first.name, 'Unnamed bus stop');
    });
  });

  group('osm alerts', () {
    final elements = <dynamic>[
      {
        'type': 'way',
        'id': 20,
        'center': {'lat': 0.0, 'lon': 0.3},
        'timestamp': '2025-03-04T10:20:30Z',
        'tags': {
          'highway': 'construction',
          'construction': 'primary',
          'name': 'NH 48',
        },
      },
      {
        'type': 'way',
        'id': 21,
        'center': {'lat': 0.0, 'lon': 0.5},
        'tags': {'highway': 'trunk', 'access': 'no'},
      },
      {
        'type': 'node',
        'id': 22,
        'lat': 0.0,
        'lon': 0.7,
        'tags': {'hazard': 'damaged_road'},
      },
      {
        'type': 'way',
        'id': 23,
        'center': {'lat': 0.0, 'lon': 0.2},
        'tags': {'highway': 'residential', 'access': 'no'},
      },
    ];

    test('classifies construction, closures and hazards; skips minor roads',
        () {
      final alerts = OverpassParsers.osmAlerts(elements, corridor);
      expect(alerts.length, 3);
      expect(alerts.first.type, AlertType.closure);
      expect(alerts.first.severity, AlertSeverity.high);
      final works = alerts.firstWhere((a) => a.type == AlertType.construction);
      expect(works.severity, AlertSeverity.medium);
      expect(works.title, 'Road under construction: NH 48');
      expect(works.description.contains('may already be finished'), isTrue);
      final hazard = alerts.firstWhere((a) => a.type == AlertType.hazard);
      expect(hazard.title, 'Hazard: damaged road');
    });

    test('every OSM alert is labelled as non-real-time map data', () {
      for (final a in OverpassParsers.osmAlerts(elements, corridor)) {
        expect(a.source, DataSource.openStreetMap);
        expect(a.source.kind, DataKind.mapData);
        expect(a.isCommunityReport, isFalse);
      }
    });

    test('last-edit timestamp is parsed when present', () {
      final works = OverpassParsers.osmAlerts(elements, corridor)
          .firstWhere((a) => a.type == AlertType.construction);
      expect(works.reportedAt, DateTime.utc(2025, 3, 4, 10, 20, 30));
    });
  });

  group('OpenCelliD parser', () {
    test('reads the count', () {
      expect(OpenCellIdParser.count({'count': 42}), 42);
      expect(OpenCellIdParser.count({'count': 0}), 0);
    });

    test('error payloads and junk are not turned into a number', () {
      var threw = 0;
      for (final bad in <dynamic>[
        {'error': 'Invalid token'},
        'oops',
        null,
        <String, dynamic>{},
      ]) {
        try {
          OpenCellIdParser.count(bad);
        } catch (_) {
          threw++;
        }
      }
      expect(threw, 4);
    });
  });
}
