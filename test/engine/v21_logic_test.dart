import 'package:flutter_test/flutter_test.dart';
import 'package:seatwise/core/constants.dart';
import 'package:seatwise/core/route_math.dart';
import 'package:seatwise/engine/confidence_explainer.dart';
import 'package:seatwise/engine/coverage_estimator.dart';
import 'package:seatwise/engine/forecast_selector.dart';
import 'package:seatwise/engine/journey_tracker.dart';
import 'package:seatwise/engine/seat_advisor.dart';
import 'package:seatwise/engine/seat_engine.dart';
import 'package:seatwise/models/attraction.dart';
import 'package:seatwise/models/coverage.dart';
import 'package:seatwise/models/emergency_facility.dart';
import 'package:seatwise/models/geo_coord.dart';
import 'package:seatwise/models/journey_session.dart';
import 'package:seatwise/models/live_journey.dart';
import 'package:seatwise/models/route_profile.dart';
import 'package:seatwise/models/route_segment.dart';
import 'package:seatwise/models/seat_advice.dart';
import 'package:seatwise/models/seat_layout.dart';
import 'package:seatwise/models/seat_recommendation.dart';
import 'package:seatwise/models/weather_point.dart';
import 'package:seatwise/services/overpass_parsers.dart';
import 'package:seatwise/services/report_parsers.dart';

List<RouteSegment> _eastbound() => const [
      RouteSegment(
        start: GeoCoord(lat: 40, lng: 0.00),
        end: GeoCoord(lat: 40, lng: 0.05),
        headingDegrees: 90,
        lengthMeters: 4000,
        cumulativeSeconds: 0,
      ),
      RouteSegment(
        start: GeoCoord(lat: 40, lng: 0.05),
        end: GeoCoord(lat: 40, lng: 0.10),
        headingDegrees: 90,
        lengthMeters: 4000,
        cumulativeSeconds: 120,
      ),
    ];

Attraction _at(String name, double lat, double lng) => Attraction(
      name: name,
      location: GeoCoord(lat: lat, lng: lng),
      category: 'viewpoint',
      prominence: 4,
    );

SeatRecommendation _rec(List<Attraction> attractions) => const SeatEngine().recommend(
      RecommendationInput(
        segments: _eastbound(),
        departure: DateTime.utc(2024, 6, 21, 12),
        weatherSamples: const [],
        attractions: attractions,
        distanceMeters: 8000,
        durationSeconds: 240,
      ),
    );

void main() {
  group('segment projection', () {
    test('a point ahead of the segment is measured to its END, not the line', () {
      const a = GeoCoord(lat: 0, lng: 0);
      const b = GeoCoord(lat: 0, lng: 0.01); // ~1.1 km east
      final ahead = RouteMath.projectOnSegment(const GeoCoord(lat: 0, lng: 0.05), a, b);
      expect(ahead.distanceMeters, closeTo(4450, 60));
    });

    test('side sign: north of an eastbound segment is LEFT, south is RIGHT', () {
      const a = GeoCoord(lat: 0, lng: 0);
      const b = GeoCoord(lat: 0, lng: 0.01);
      expect(RouteMath.projectOnSegment(const GeoCoord(lat: 0.002, lng: 0.005), a, b).cross, greaterThan(0));
      expect(RouteMath.projectOnSegment(const GeoCoord(lat: -0.002, lng: 0.005), a, b).cross, lessThan(0));
    });
  });

  group('scenic side classification', () {
    test('places beside the road get the correct side', () {
      final rec = _rec([
        _at('north', 40.009, 0.05),
        _at('south', 39.991, 0.05),
      ]);
      expect(rec.attractions.firstWhere((a) => a.name == 'north').side, SeatSide.left);
      expect(rec.attractions.firstWhere((a) => a.name == 'south').side, SeatSide.right);
    });

    test('a place on the road centre line has no side', () {
      final rec = _rec([_at('on-road', 40.00005, 0.03)]);
      expect(rec.attractions.single.side, SeatSide.either);
    });

    test('a place far beyond the route end is not treated as beside it', () {
      // 17 km past the end, exactly on the extension of the last segment.
      final rec = _rec([_at('far-ahead', 40, 0.30), _at('near', 40.009, 0.05)]);
      expect(rec.attractions.any((a) => a.name == 'far-ahead'), isFalse);
      expect(rec.attractions.any((a) => a.name == 'near'), isTrue);
    });

    test('distance from the route is measured to the segment', () {
      final rec = _rec([_at('north', 40.009, 0.05)]);
      expect(rec.attractions.single.distanceFromRouteMeters, closeTo(995, 25));
    });
  });

  group('prominence rename stays compatible', () {
    test('reads the old rating key and writes prominence', () {
      final old = Attraction.fromJson({
        'name': 'X',
        'location': {'lat': 1.0, 'lng': 2.0},
        'category': 'peak',
        'rating': 3.5,
        'side': 'left',
        'distanceFromRouteMeters': 10.0,
      });
      expect(old.prominence, 3.5);
      final json = old.toJson();
      expect(json['prominence'], 3.5);
      expect(json.containsKey('rating'), isFalse);
    });
  });

  group('forecast selection', () {
    final now = DateTime.utc(2026, 1, 1, 12);

    test('chooses current weather soon, forecast later, nothing too far ahead', () {
      expect(ForecastSelector.lookupFor(now, now.add(const Duration(minutes: 30))), WeatherLookup.current);
      expect(ForecastSelector.lookupFor(now, now.subtract(const Duration(hours: 2))), WeatherLookup.current);
      expect(ForecastSelector.lookupFor(now, now.add(const Duration(hours: 10))), WeatherLookup.forecast);
      expect(ForecastSelector.lookupFor(now, now.add(const Duration(days: 4))), WeatherLookup.forecast);
      expect(ForecastSelector.lookupFor(now, now.add(const Duration(days: 6))), WeatherLookup.unavailable);
    });

    Map<String, dynamic> slot(DateTime t, {double temp = 20, String main = 'Clear', double clouds = 10, double? rain3h}) => {
          'dt': t.millisecondsSinceEpoch ~/ 1000,
          'main': {'temp': temp},
          'clouds': {'all': clouds},
          'weather': [
            {'main': main, 'description': main.toLowerCase(), 'icon': '01d'},
          ],
          if (rain3h != null) 'rain': {'3h': rain3h},
        };

    test('picks the slot nearest the arrival time', () {
      final json = {
        'list': [
          slot(DateTime.utc(2026, 1, 2, 0), temp: 10),
          slot(DateTime.utc(2026, 1, 2, 3), temp: 12),
          slot(DateTime.utc(2026, 1, 2, 6), temp: 14, main: 'Rain', clouds: 90, rain3h: 6),
        ],
      };
      final w = ForecastSelector.pick(json, DateTime.utc(2026, 1, 2, 5, 10))!;
      expect(w.temperatureC, 14);
      expect(w.condition, 'Rain');
      expect(w.rainMmPerHour, closeTo(2, 1e-9));
      expect(w.source, WeatherSource.forecast);
      expect(w.forecastAt, DateTime.utc(2026, 1, 2, 6));
    });

    test('returns null instead of guessing when no slot is near', () {
      final json = {'list': [slot(DateTime.utc(2026, 1, 2, 0))]};
      expect(ForecastSelector.pick(json, DateTime.utc(2026, 1, 4)), isNull);
      expect(ForecastSelector.pick({'list': <dynamic>[]}, DateTime.utc(2026, 1, 2)), isNull);
      expect(ForecastSelector.pick({'oops': 1}, DateTime.utc(2026, 1, 2)), isNull);
    });

    test('weather JSON round-trips and old saved JSON still loads', () {
      final w = ForecastSelector.pick(
        {'list': [slot(DateTime.utc(2026, 1, 2, 6), temp: 14)]},
        DateTime.utc(2026, 1, 2, 6),
      )!;
      final back = WeatherPoint.fromJson(w.toJson());
      expect(back.source, WeatherSource.forecast);
      expect(back.forecastAt, w.forecastAt);
      final old = WeatherPoint.fromJson({
        'temperatureC': 20.0, 'cloudPercent': 10.0, 'condition': 'Clear',
        'description': 'clear', 'icon': '01d',
      });
      expect(old.source, WeatherSource.current);
      expect(old.forecastAt, isNull);
    });
  });

  group('live ETA', () {
    // 20 km eastbound route, planned 30 minutes (about 11 m/s).
    List<GeoCoord> route() => [for (var i = 0; i <= 20; i++) GeoCoord(lat: 0, lng: i * 0.009)];
    GeoCoord at(double km) => GeoCoord(lat: 0, lng: km / 111.32);
    final t0 = DateTime.utc(2026, 1, 1, 8);

    test('before any pace data it says the ETA is the typical drive time', () {
      final tr = JourneyTracker(polyline: route(), plannedDurationSeconds: 1800);
      expect(tr.update(position: at(0.5), time: t0).etaBasis, EtaBasis.planned);
    });

    test('a slow real pace (traffic, stops) pushes the ETA out', () {
      final tr = JourneyTracker(polyline: route(), plannedDurationSeconds: 1800);
      tr.update(position: at(0.2), time: t0);
      // 10 minutes later only 2.2 km further: about 3.7 m/s, far below plan.
      final p = tr.update(
        position: at(2.4),
        time: t0.add(const Duration(minutes: 10)),
        speedMetersPerSecond: 12,
      );
      expect(p.etaBasis, EtaBasis.journeyPace);
      // The plan alone would predict about 27 min left (17.6 km at 11 m/s);
      // the real pace so far (3.7 m/s) pulls the estimate well beyond that.
      expect(p.remainingDuration.inMinutes, greaterThan(35));
    });

    test('a fast real pace brings the ETA in', () {
      final tr = JourneyTracker(polyline: route(), plannedDurationSeconds: 3600);
      tr.update(position: at(0.2), time: t0);
      final p = tr.update(
        position: at(8.2),
        time: t0.add(const Duration(minutes: 5)),
        speedMetersPerSecond: 28,
      );
      expect(p.etaBasis, EtaBasis.journeyPace);
      expect(p.remainingDuration.inMinutes, lessThan(20));
    });

    test('every ETA basis has a label for the UI', () {
      for (final b in EtaBasis.values) {
        expect(b.label.isNotEmpty, isTrue);
      }
    });
  });

  group('coverage honesty', () {
    const est = CoverageEstimator();
    CoverageSample s(double km, CoverageLevel l) => CoverageSample(
          location: const GeoCoord(lat: 0, lng: 0),
          distanceAlongRouteMeters: km * 1000,
          towerCount: 0,
          level: l,
        );

    test('"no records" is a separate category from "weak" and from "failed"', () {
      expect(est.classify(0), CoverageLevel.noRecords);
      expect(est.classify(2), CoverageLevel.possiblyWeak);
      expect(est.classify(null), CoverageLevel.noData);
      expect({CoverageLevel.noRecords, CoverageLevel.possiblyWeak, CoverageLevel.noData}.length, 3);
    });

    test('unmapped stretches are reported separately from weak ones', () {
      final samples = [
        s(0, CoverageLevel.likelyGood),
        s(50, CoverageLevel.noRecords),
        s(100, CoverageLevel.possiblyWeak),
        s(150, CoverageLevel.likelyGood),
      ];
      expect(est.unmappedStretches(samples, 150000).length, 1);
      expect(est.weakStretches(samples, 150000).length, 1);
      expect(est.unmappedStretches(samples, 150000).single.startKm, 25);
      expect(est.weakStretches(samples, 150000).single.startKm, 75);
    });
  });

  group('bus layouts', () {
    test('back-bench layout has one extra seat in the last row', () {
      final l = BusLayout.standard2x2Bench;
      expect(l.seats.length, 45);
      final last = l.seats.where((s) => s.row == l.rows).toList();
      expect(last.length, 5);
      expect(last.where((s) => s.isWindow).length, 2);
      expect(last.where((s) => s.side == SeatSide.either).length, 1);
    });

    test('custom layouts are clamped and round-trip through their id', () {
      final c = BusLayout.custom(rows: 99, leftColumns: 9, rightColumns: -4);
      expect(c.rows, 20);
      expect(c.leftColumns, 3);
      expect(c.rightColumns, 0);
      final again = BusLayout.byId(BusLayout.custom(rows: 14, leftColumns: 2, rightColumns: 2, rearBench: true).id);
      expect(again.rows, 14);
      expect(again.seats.length, 14 * 4 + 1);
    });

    test('unknown or malformed layout ids fall back to the standard layout', () {
      expect(BusLayout.byId(null).id, '2x2');
      expect(BusLayout.byId('c-x-y').id, '2x2');
      expect(BusLayout.byId('c-a-b-c-d').id, '2x2');
    });

    test('the advisor handles a bench centre seat without error', () {
      const profile = RouteProfile(
        distanceMeters: 100000,
        durationSeconds: 7200,
        turnDegreesPerKm: 10,
        sharpCurveCount: 0,
        curviness: Curviness.gentle,
        leftSunShare: 0.9,
        rightSunShare: 0.1,
        sunStrength: 0.7,
        nightFraction: 0,
      );
      final all = const SeatAdvisor().adviseAll(
        layout: BusLayout.standard2x2Bench,
        profile: profile,
        goal: SeatGoal.sleep,
      );
      expect(all.length, 45);
      expect(all.every((a) => a.score >= 0 && a.score <= 100), isTrue);
    });
  });

  group('confidence explainer', () {
    SeatRecommendation rec({double confidence = 0.8, List<WeatherPoint> weather = const [], int sights = 0}) {
      const base = SideScores(comfort: 80, scenic: 50, weather: 50, total: 80);
      const other = SideScores(comfort: 40, scenic: 50, weather: 50, total: 40);
      return SeatRecommendation(
        recommendedSide: SeatSide.left,
        confidence: confidence,
        leftScores: base,
        rightScores: other,
        headline: 'h',
        reasons: const [],
        etaSeconds: 3600,
        crowdLevel: 0.5,
        attractions: [for (var i = 0; i < sights; i++) _at('p$i', 40.009, 0.05)],
        weatherSamples: weather,
        sunOnRightFraction: 0.2,
      );
    }

    const w = WeatherPoint(
      temperatureC: 20, cloudPercent: 0, condition: 'Clear', description: '', icon: '01d',
    );
    final forecast = WeatherPoint(
      temperatureC: 20, cloudPercent: 0, condition: 'Clear', description: '', icon: '01d',
      source: WeatherSource.forecast, forecastAt: DateTime.utc(2026),
    );

    test('thin weather data caps overall confidence and explains why', () {
      final c = const ConfidenceExplainer().explain(rec());
      expect(c.overall, Reliability.medium);
      expect(c.factors.any((f) => f.label == 'Weather data' && f.level == Reliability.low), isTrue);
    });

    test('forecast weather plus a clear gap is high confidence', () {
      final c = const ConfidenceExplainer().explain(rec(weather: [forecast], sights: 6));
      expect(c.overall, Reliability.high);
    });

    test('current-only weather is medium; every factor explains itself', () {
      final c = const ConfidenceExplainer().explain(rec(weather: [w], sights: 2));
      expect(c.factors.firstWhere((f) => f.label == 'Weather data').level, Reliability.medium);
      expect(c.factors.every((f) => f.detail.isNotEmpty), isTrue);
      expect(c.factors.any((f) => f.label == 'Timing'), isTrue);
    });
  });

  group('emergency data freshness', () {
    final corridor = RouteCorridor.fromPolyline([
      for (var i = 0; i <= 50; i++) GeoCoord(lat: 0, lng: i * 0.009),
    ]);

    EmergencyFacility parse(Map<String, dynamic> el) =>
        OverpassParsers.facilities([el], corridor).single;

    test('check_date beats last edit; ancient or undated data is stale', () {
      final f = parse({
        'type': 'node', 'id': 7, 'lat': 0.001, 'lon': 0.1, 'timestamp': '2019-01-01T00:00:00Z',
        'tags': {'amenity': 'hospital', 'name': 'H', 'check_date': '2026-03-01'},
      });
      final now = DateTime.utc(2026, 12, 1);
      expect(f.freshnessDate, DateTime.parse('2026-03-01'));
      expect(f.isStale(now), isFalse);

      final old = parse({
        'type': 'node', 'id': 8, 'lat': 0.001, 'lon': 0.1, 'timestamp': '2019-01-01T00:00:00Z',
        'tags': {'amenity': 'hospital', 'name': 'H'},
      });
      expect(old.isStale(now), isTrue);

      final undated = parse({
        'type': 'node', 'id': 9, 'lat': 0.001, 'lon': 0.1, 'tags': {'amenity': 'police'},
      });
      expect(undated.freshnessDate, isNull);
      expect(undated.isStale(now), isTrue);
    });

    test('links to the right OpenStreetMap page', () {
      final n = parse({'type': 'node', 'id': 7, 'lat': 0.0, 'lon': 0.1, 'tags': {'amenity': 'police'}});
      final w = parse({'type': 'way', 'id': 55, 'center': {'lat': 0.0, 'lon': 0.1}, 'tags': {'amenity': 'police'}});
      expect(n.osmUrl, 'https://www.openstreetmap.org/node/7');
      expect(w.osmUrl, 'https://www.openstreetmap.org/way/55');
    });
  });

  group('community report moderation', () {
    final corridor = RouteCorridor.fromPolyline([
      for (var i = 0; i <= 50; i++) GeoCoord(lat: 0, lng: i * 0.009),
    ]);

    test('reports flagged by several people are hidden', () {
      Map<String, dynamic> doc(int flags) => {
            'type': 'hazard', 'severity': 'low', 'lat': 0.0, 'lng': 0.1, 'flagCount': flags,
          };
      final when = DateTime.utc(2026);
      expect(ReportParsers.communityAlert('a', doc(0), when, corridor), isNotNull);
      expect(ReportParsers.communityAlert('b', doc(AppConstants.reportHideFlagCount - 1), when, corridor), isNotNull);
      expect(ReportParsers.communityAlert('c', doc(AppConstants.reportHideFlagCount), when, corridor), isNull);
    });
  });

  group('interrupted journey session', () {
    JourneySession session({int saved = 1000}) => JourneySession(
          title: 'A → B',
          originLat: 1, originLng: 2, destinationLat: 3, destinationLng: 4,
          departureMillis: 500, durationSeconds: 3600, distanceMeters: 50000,
          recommendationJson: const {'x': 1}, savedAtMillis: saved, lastAlongMeters: 12000,
        );

    test('round-trips through JSON', () {
      final back = JourneySession.tryParse(session().toJson())!;
      expect(back.title, 'A → B');
      expect(back.lastAlongMeters, 12000);
      expect(back.recommendationJson['x'], 1);
    });

    test('corrupted or partial data means nothing to resume, never a crash', () {
      expect(JourneySession.tryParse(null), isNull);
      expect(JourneySession.tryParse('junk'), isNull);
      expect(JourneySession.tryParse(<String, dynamic>{}), isNull);
      final broken = session().toJson()..remove('originLat');
      expect(JourneySession.tryParse(broken), isNull);
      final wrongType = session().toJson()..['recommendation'] = 5;
      expect(JourneySession.tryParse(wrongType), isNull);
    });

    test('old sessions are not offered for resuming', () {
      final saved = DateTime.utc(2026, 1, 1, 8).millisecondsSinceEpoch;
      final s = session(saved: saved);
      expect(s.isFresh(DateTime.utc(2026, 1, 1, 20)), isTrue);
      expect(s.isFresh(DateTime.utc(2026, 1, 3)), isFalse);
    });
  });
}
