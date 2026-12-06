import 'package:flutter_test/flutter_test.dart';
import 'package:seatwise/core/geo.dart';
import 'package:seatwise/core/route_math.dart';
import 'package:seatwise/core/ttl_cache.dart';
import 'package:seatwise/models/geo_coord.dart';

/// Straight eastbound line along the equator, ~11.1 km per 0.1 degree.
List<GeoCoord> _line() => [
      for (var i = 0; i <= 10; i++) GeoCoord(lat: 0, lng: i * 0.1),
    ];

void main() {
  group('RouteMath', () {
    test('cumulative distance matches haversine total', () {
      final pts = _line();
      final cum = RouteMath.cumulativeDistances(pts);
      expect(cum.first, 0);
      expect(cum.last, closeTo(Geo.distanceMeters(pts.first, pts.last), 1));
    });

    test('project finds the along-route distance and off-route offset', () {
      final pts = _line();
      final cum = RouteMath.cumulativeDistances(pts);
      // 0.5 degrees east and ~1.1 km north of the line.
      final hit =
          RouteMath.project(pts, cum, const GeoCoord(lat: 0.01, lng: 0.5));
      expect(hit.alongMeters, closeTo(cum.last / 2, 100));
      expect(hit.offMeters, closeTo(1112, 20));
    });

    test('project clamps to the route ends', () {
      final pts = _line();
      final cum = RouteMath.cumulativeDistances(pts);
      final before =
          RouteMath.project(pts, cum, const GeoCoord(lat: 0, lng: -0.2));
      final after = RouteMath.project(pts, cum, const GeoCoord(lat: 0, lng: 2));
      expect(before.alongMeters, closeTo(0, 1));
      expect(after.alongMeters, closeTo(cum.last, 1));
    });

    test('simplify keeps a straight line to its two ends', () {
      final simplified = RouteMath.simplify(_line(), 50);
      expect(simplified.length, 2);
      expect(simplified.first, _line().first);
      expect(simplified.last, _line().last);
    });

    test('simplify keeps a real corner', () {
      final pts = [
        const GeoCoord(lat: 0, lng: 0),
        const GeoCoord(lat: 0, lng: 0.1),
        const GeoCoord(lat: 0.1, lng: 0.1),
      ];
      expect(RouteMath.simplify(pts, 50).length, 3);
    });

    test('simplifyToMax honours the vertex cap on a wiggly route', () {
      final pts = [
        for (var i = 0; i < 2000; i++)
          GeoCoord(lat: (i % 2) * 0.0005, lng: i * 0.001),
      ];
      final out = RouteMath.simplifyToMax(pts, 120);
      expect(out.length, lessThanOrEqualTo(120));
      expect(out.first, pts.first);
      expect(out.last, pts.last);
    });

    test('resample returns evenly spaced points including both ends', () {
      final pts = _line();
      final out = RouteMath.resample(pts, 10000);
      expect(out.first, pts.first);
      expect(out.last, pts.last);
      final d = Geo.distanceMeters(out[0], out[1]);
      expect(d, lessThanOrEqualTo(10000));
    });

    test('cellsAlong covers every 0.1 degree cell the route crosses', () {
      final cells = RouteMath.cellsAlong(_line());
      expect(cells.length, greaterThanOrEqualTo(10));
      expect(cells.contains('0_0'), isTrue);
      expect(cells.contains('0_9'), isTrue);
    });

    test('cellId handles negative coordinates', () {
      expect(
        RouteMath.cellId(const GeoCoord(lat: -3.05, lng: -77.01)),
        '-31_-771',
      );
    });
  });

  group('RouteCorridor', () {
    test('locate scales distance-along to the full route length', () {
      final corridor = RouteCorridor.fromPolyline(_line(), maxVertices: 5);
      final hit = corridor.locate(const GeoCoord(lat: 0.002, lng: 0.5));
      expect(hit.alongMeters, closeTo(corridor.fullLengthMeters / 2, 200));
      expect(hit.offMeters, lessThan(300));
    });

    test('overpassAround builds a polyline filter', () {
      final corridor = RouteCorridor.fromPolyline(_line());
      final f = corridor.overpassAround(3000);
      expect(f.startsWith('around:3000,0.00000,0.00000'), isTrue);
    });
  });

  group('TtlCache', () {
    test('returns cached value until it expires', () {
      var now = DateTime(2026, 1, 1, 12);
      final cache = TtlCache<String, int>(
        ttl: const Duration(minutes: 10),
        clock: () => now,
      );
      cache.set('a', 1);
      expect(cache.get('a'), 1);
      now = now.add(const Duration(minutes: 11));
      expect(cache.get('a'), isNull);
    });

    test('evicts the oldest entry beyond maxEntries', () {
      final cache =
          TtlCache<int, int>(ttl: const Duration(hours: 1), maxEntries: 2);
      cache.set(1, 1);
      cache.set(2, 2);
      cache.set(3, 3);
      expect(cache.get(1), isNull);
      expect(cache.get(3), 3);
    });

    test('getOrLoad de-duplicates concurrent loads and does not cache errors',
        () async {
      final cache = TtlCache<String, int>(ttl: const Duration(hours: 1));
      var calls = 0;
      Future<int> loader() async {
        calls++;
        await Future<void>.delayed(const Duration(milliseconds: 10));
        return 7;
      }

      final results = await Future.wait([
        cache.getOrLoad('k', loader),
        cache.getOrLoad('k', loader),
      ]);
      expect(results, [7, 7]);
      expect(calls, 1);

      var failures = 0;
      Future<int> bad() async {
        failures++;
        throw StateError('boom');
      }

      for (var i = 0; i < 2; i++) {
        try {
          await cache.getOrLoad('bad', bad);
        } catch (_) {}
      }
      expect(failures, 2);
    });
  });
}
