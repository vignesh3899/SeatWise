import 'package:flutter_test/flutter_test.dart';
import 'package:seatwise/engine/route_analyzer.dart';
import 'package:seatwise/models/geo_coord.dart';
import 'package:seatwise/models/route_profile.dart';

List<GeoCoord> _straightEast() => [
      for (var i = 0; i <= 40; i++) GeoCoord(lat: 40, lng: i * 0.01),
    ];

/// Zig-zag: heading alternates by ~90 degrees every ~1 km.
List<GeoCoord> _switchbacks() {
  final pts = <GeoCoord>[];
  var lat = 12.0;
  var lng = 77.0;
  for (var i = 0; i < 40; i++) {
    pts.add(GeoCoord(lat: lat, lng: lng));
    if (i.isEven) {
      lng += 0.009;
    } else {
      lat += 0.009;
    }
  }
  return pts;
}

void main() {
  const analyzer = RouteAnalyzer();

  test('straight road has almost no turning', () {
    final stats = RouteAnalyzer.measureCurves(_straightEast());
    expect(stats.turnDegreesPerKm, lessThan(5));
    expect(stats.sharpCurves, 0);
    expect(RouteAnalyzer.classify(stats.turnDegreesPerKm), Curviness.gentle);
  });

  test('switchback road is classed as winding with sharp curves', () {
    final stats = RouteAnalyzer.measureCurves(_switchbacks());
    expect(stats.turnDegreesPerKm, greaterThan(60));
    expect(stats.sharpCurves, greaterThan(5));
    expect(RouteAnalyzer.classify(stats.turnDegreesPerKm), Curviness.winding);
  });

  test('midday eastbound trip: sun mostly on the right, no night', () {
    final p = analyzer.analyze(
      polyline: _straightEast(),
      distanceMeters: 34000,
      durationSeconds: 2400,
      departure: DateTime.utc(2024, 6, 21, 11, 40),
    );
    expect(p.rightSunShare, greaterThan(p.leftSunShare));
    expect(p.nightFraction, lessThan(0.05));
    expect(p.sunStrength, greaterThan(0.3));
    expect(p.firstDarkAt, isNull);
  });

  test('midnight trip is flagged as night with no sun side', () {
    final p = analyzer.analyze(
      polyline: _straightEast(),
      distanceMeters: 34000,
      durationSeconds: 2400,
      departure: DateTime.utc(2024, 6, 21, 0),
    );
    expect(p.nightFraction, greaterThan(0.95));
    expect(p.sunStrength, lessThan(0.05));
    expect(p.leftSunShare, 0.5);
    expect(p.firstDarkAt, isNotNull);
    expect(p.hasNightPortion, isTrue);
  });

  test('dusk trip is partly in the dark', () {
    // Around Greenwich, 40N, June: sunset ~19:25 UTC. Leave 18:45, 3 h trip.
    final p = analyzer.analyze(
      polyline: _straightEast(),
      distanceMeters: 34000,
      durationSeconds: 3 * 3600,
      departure: DateTime.utc(2024, 6, 21, 18, 45),
    );
    expect(p.nightFraction, greaterThan(0.3));
    expect(p.nightFraction, lessThan(1.0));
  });
}
