import 'package:flutter_test/flutter_test.dart';
import 'package:seatwise/engine/coverage_estimator.dart';
import 'package:seatwise/engine/crowd_estimator.dart';
import 'package:seatwise/models/bus_stop.dart';
import 'package:seatwise/models/coverage.dart';
import 'package:seatwise/models/geo_coord.dart';

void main() {
  const crowd = CrowdEstimator();
  final now = DateTime.utc(2026, 1, 1, 12);

  StopCrowdReport r(String id, CrowdLevel l, int minutesAgo) => StopCrowdReport(
        stopId: id,
        level: l,
        createdAt: now.subtract(Duration(minutes: minutesAgo)),
      );

  group('CrowdEstimator', () {
    test('no reports means no level (never guesses)', () {
      final e = crowd.estimate('n1', const [], now: now);
      expect(e.hasData, isFalse);
      expect(e.level, isNull);
      expect(e.reportCount, 0);
    });

    test('reports for other stops are ignored', () {
      final e = crowd.estimate('n1', [r('n2', CrowdLevel.high, 1)], now: now);
      expect(e.hasData, isFalse);
    });

    test('reports older than the window are ignored', () {
      final e = crowd.estimate('n1', [r('n1', CrowdLevel.high, 120)], now: now);
      expect(e.hasData, isFalse);
    });

    test('two independent reports set the level and last-updated time', () {
      final e = crowd.estimate(
        'n1',
        [r('n1', CrowdLevel.high, 5), r('n1', CrowdLevel.high, 8)],
        now: now,
      );
      expect(e.level, CrowdLevel.high);
      expect(e.reportCount, 2);
      expect(e.lastUpdated, now.subtract(const Duration(minutes: 5)));
    });

    test('a single report is not enough to call a level', () {
      final e = crowd.estimate('n1', [r('n1', CrowdLevel.high, 5)], now: now);
      expect(e.level, isNull);
      expect(e.hasData, isFalse);
      expect(e.needsMoreReports, isTrue);
      expect(e.reportCount, 1);
    });

    test('the minimum can be configured', () {
      const strict = CrowdEstimator(minReports: 3);
      final e = strict.estimate(
        'n1',
        [r('n1', CrowdLevel.high, 1), r('n1', CrowdLevel.high, 2)],
        now: now,
      );
      expect(e.level, isNull);
      expect(e.needsMoreReports, isTrue);
    });

    test('newer reports outweigh older ones', () {
      final e = crowd.estimate(
        'n1',
        [
          r('n1', CrowdLevel.high, 80),
          r('n1', CrowdLevel.low, 2),
        ],
        now: now,
      );
      expect(e.level, CrowdLevel.low);
      expect(e.reportCount, 2);
    });

    test('mixed fresh reports average to medium', () {
      final e = crowd.estimate(
        'n1',
        [
          r('n1', CrowdLevel.low, 3),
          r('n1', CrowdLevel.high, 3),
          r('n1', CrowdLevel.medium, 3),
        ],
        now: now,
      );
      expect(e.level, CrowdLevel.medium);
    });

    test('future-dated reports (clock skew) are ignored', () {
      final e = crowd.estimate(
        'n1',
        [
          StopCrowdReport(
            stopId: 'n1',
            level: CrowdLevel.high,
            createdAt: now.add(const Duration(hours: 2)),
          ),
        ],
        now: now,
      );
      expect(e.hasData, isFalse);
    });

    test('estimateAll returns one estimate per stop', () {
      final all = crowd.estimateAll(
        [
          r('a', CrowdLevel.low, 1),
          r('b', CrowdLevel.high, 1),
          r('a', CrowdLevel.low, 2),
        ],
        now: now,
      );
      expect(all.length, 2);
      expect(all['a']!.reportCount, 2);
      expect(all['a']!.level, CrowdLevel.low);
      expect(all['b']!.level, isNull);
      expect(all['b']!.needsMoreReports, isTrue);
    });
  });

  group('CoverageEstimator', () {
    const est = CoverageEstimator();

    test('classifies by tower count and treats a failed lookup as no data', () {
      expect(est.classify(null), CoverageLevel.noData);
      expect(est.classify(0), CoverageLevel.noRecords);
      expect(est.classify(1), CoverageLevel.possiblyWeak);
      expect(est.classify(2), CoverageLevel.possiblyWeak);
      expect(est.classify(3), CoverageLevel.likelyFair);
      expect(est.classify(9), CoverageLevel.likelyFair);
      expect(est.classify(10), CoverageLevel.likelyGood);
    });

    test('samplePoints includes both ends and spans the route', () {
      final pts = [
        for (var i = 0; i <= 10; i++) GeoCoord(lat: 0, lng: i * 0.1),
      ];
      final s = est.samplePoints(pts, 5);
      expect(s.length, 5);
      expect(s.first.alongMeters, 0);
      expect(s.last.point, pts.last);
      expect(s[2].alongMeters, closeTo(s.last.alongMeters / 2, 1));
    });

    CoverageSample sample(double km, CoverageLevel l) => CoverageSample(
          location: const GeoCoord(lat: 0, lng: 0),
          distanceAlongRouteMeters: km * 1000,
          towerCount: 1,
          level: l,
        );

    test('weakStretches merges consecutive weak samples', () {
      final stretches = est.weakStretches(
        [
          sample(0, CoverageLevel.likelyGood),
          sample(50, CoverageLevel.possiblyWeak),
          sample(100, CoverageLevel.possiblyWeak),
          sample(150, CoverageLevel.likelyGood),
          sample(200, CoverageLevel.possiblyWeak),
        ],
        200000,
      );
      expect(stretches.length, 2);
      expect(stretches[0].startKm, 25);
      expect(stretches[0].endKm, 125);
      expect(stretches[1].startKm, 175);
      expect(stretches[1].endKm, 200);
    });

    test('no weak samples means no stretches', () {
      expect(
        est.weakStretches([sample(0, CoverageLevel.likelyGood)], 1000),
        isEmpty,
      );
    });
  });
}
