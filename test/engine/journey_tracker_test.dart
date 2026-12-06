import 'package:flutter_test/flutter_test.dart';
import 'package:seatwise/core/geo.dart';
import 'package:seatwise/engine/journey_tracker.dart';
import 'package:seatwise/models/geo_coord.dart';

/// 20 km eastbound line along the equator.
List<GeoCoord> _route() =>
    [for (var i = 0; i <= 20; i++) GeoCoord(lat: 0, lng: i * 0.009)];

GeoCoord _at(double km, {double offNorthKm = 0}) =>
    GeoCoord(lat: offNorthKm / 110.54, lng: km / 111.32);

void main() {
  final t0 = DateTime.utc(2026, 1, 1, 8);

  JourneyTracker tracker({double seconds = 1800}) =>
      JourneyTracker(polyline: _route(), plannedDurationSeconds: seconds);

  test('progress follows the position along the route', () {
    final tr = tracker();
    final p = tr.update(position: _at(10), time: t0);
    expect(p.fractionComplete, closeTo(0.5, 0.02));
    expect(p.remainingMeters, closeTo(p.totalMeters / 2, 400));
    expect(p.isOffRoute, isFalse);
    expect(p.hasArrived, isFalse);
  });

  test('ETA uses the planned speed before any GPS speed is known', () {
    final tr = tracker(seconds: 1800); // ~11 m/s
    final p = tr.update(position: _at(10), time: t0);
    expect(p.remainingDuration.inSeconds, closeTo(900, 60));
    expect(p.estimatedArrival, t0.add(p.remainingDuration));
  });

  test('a slower GPS speed pushes the ETA out', () {
    final fast = tracker();
    final slow = tracker();
    final a =
        fast.update(position: _at(10), time: t0, speedMetersPerSecond: 20);
    final b = slow.update(position: _at(10), time: t0, speedMetersPerSecond: 4);
    expect(
      b.remainingDuration.inSeconds,
      greaterThan(a.remainingDuration.inSeconds),
    );
  });

  test('ETA never becomes absurd when the bus is stopped', () {
    final tr = tracker();
    final p = tr.update(position: _at(5), time: t0, speedMetersPerSecond: 0);
    // Min speed 3 m/s caps the estimate at remaining / 3.
    expect(
      p.remainingDuration.inSeconds,
      lessThanOrEqualTo((15000 / 3).round() + 5),
    );
  });

  test('being far from the route is flagged only after repeated fixes', () {
    final tr = tracker();
    final first = tr.update(position: _at(10, offNorthKm: 2), time: t0);
    expect(first.isOffRoute, isFalse);
    final second = tr.update(position: _at(10.1, offNorthKm: 2), time: t0);
    expect(second.isOffRoute, isTrue);
    expect(second.offRouteMeters, closeTo(2000, 50));
    final back = tr.update(position: _at(10.2), time: t0);
    expect(back.isOffRoute, isFalse);
  });

  test('arrival triggers near the destination and latches', () {
    final tr = tracker();
    tr.update(position: _at(19), time: t0);
    final arrived = tr.update(position: _at(19.85), time: t0);
    expect(arrived.hasArrived, isTrue);
    expect(arrived.remainingDuration, Duration.zero);
    expect(arrived.fractionComplete, 1.0);
    // Still arrived even if the GPS wanders back a bit.
    final later = tr.update(position: _at(19.5), time: t0);
    expect(later.hasArrived, isTrue);
  });

  test('small GPS jitter backwards does not reduce progress', () {
    final tr = tracker();
    final a = tr.update(position: _at(10), time: t0);
    final b = tr.update(position: _at(9.95), time: t0);
    expect(b.distanceAlongMeters, a.distanceAlongMeters);
  });

  test('distance to destination is consistent with geometry', () {
    final tr = tracker();
    final p = tr.update(position: _at(5), time: t0);
    final direct = Geo.distanceMeters(p.position, _route().last);
    expect(p.remainingMeters, closeTo(direct, 300));
  });
}
