import 'package:flutter_test/flutter_test.dart';
import 'package:seatwise/core/route_math.dart';
import 'package:seatwise/models/bus_stop.dart';
import 'package:seatwise/models/data_source.dart';
import 'package:seatwise/models/geo_coord.dart';
import 'package:seatwise/models/live_journey.dart';
import 'package:seatwise/models/route_alert.dart';
import 'package:seatwise/services/report_parsers.dart';

void main() {
  final corridor = RouteCorridor.fromPolyline([
    for (var i = 0; i <= 50; i++) GeoCoord(lat: 0, lng: i * 0.009),
  ]);
  final when = DateTime.utc(2026, 1, 1, 22);

  group('community alerts', () {
    test('valid report becomes a community-labelled alert', () {
      final a = ReportParsers.communityAlert(
        'abc',
        {
          'type': 'accident',
          'severity': 'high',
          'lat': 0.001,
          'lng': 0.2,
          'note': '  Truck overturned  ',
        },
        when,
        corridor,
      )!;
      expect(a.id, 'c_abc');
      expect(a.type, AlertType.accident);
      expect(a.severity, AlertSeverity.high);
      expect(a.description, 'Truck overturned');
      expect(a.reportedAt, when);
      expect(a.source, DataSource.communityReports);
      expect(a.isCommunityReport, isTrue);
    });

    test('unknown type or missing coordinates are dropped, not guessed', () {
      expect(
        ReportParsers.communityAlert(
          '1',
          {'type': 'ufo', 'lat': 0, 'lng': 0.1},
          when,
          corridor,
        ),
        isNull,
      );
      expect(
        ReportParsers.communityAlert('2', {'type': 'hazard'}, when, corridor),
        isNull,
      );
      expect(
        ReportParsers.communityAlert(
          '3',
          {'type': 'hazard', 'lat': 'x', 'lng': 1},
          when,
          corridor,
        ),
        isNull,
      );
    });

    test('reports far from the route are ignored', () {
      expect(
        ReportParsers.communityAlert(
          '4',
          {'type': 'hazard', 'lat': 0.5, 'lng': 0.2},
          when,
          corridor,
        ),
        isNull,
      );
    });

    test('unknown severity falls back to medium; long notes are cut', () {
      final a = ReportParsers.communityAlert(
        '5',
        {
          'type': 'hazard',
          'severity': '???',
          'lat': 0.0,
          'lng': 0.1,
          'note': 'x' * 500,
        },
        when,
        corridor,
      )!;
      expect(a.severity, AlertSeverity.medium);
      expect(a.description.length, ReportParsers.maxNoteLength);
    });
  });

  group('crowd reports', () {
    test('valid report parses', () {
      final r =
          ReportParsers.crowdReport({'stopId': 'n12', 'level': 'high'}, when)!;
      expect(r.stopId, 'n12');
      expect(r.level, CrowdLevel.high);
      expect(r.createdAt, when);
    });

    test('invalid level or id is rejected', () {
      expect(
        ReportParsers.crowdReport({'stopId': 'n1', 'level': 'packed'}, when),
        isNull,
      );
      expect(
        ReportParsers.crowdReport({'stopId': '', 'level': 'low'}, when),
        isNull,
      );
      expect(ReportParsers.crowdReport({'level': 'low'}, when), isNull);
    });
  });

  group('TrustedContact', () {
    test('phone validation accepts common formats', () {
      expect(TrustedContact.validatePhone('+91 98765-43210'), isNull);
      expect(TrustedContact.validatePhone('(080) 2345 6789'), isNull);
    });

    test('phone validation rejects junk', () {
      expect(TrustedContact.validatePhone('abc'), isNotNull);
      expect(TrustedContact.validatePhone('123'), isNotNull);
      expect(TrustedContact.validatePhone('+1234567890123456789'), isNotNull);
    });

    test('normalizePhone strips formatting and round-trips JSON', () {
      expect(TrustedContact.normalizePhone('+91 98765-43210'), '+919876543210');
      const c = TrustedContact(name: 'Amma', phone: '+919876543210');
      expect(TrustedContact.fromJson(c.toJson()), c);
    });
  });
}
