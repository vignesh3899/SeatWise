// Guards the Dart engine against silently drifting from the saved reference
// results that the TypeScript Cloud Function engine is also tested against
// (functions/test/parity.test.ts). If this fails after an intentional engine
// change, change the TypeScript engine to match and regenerate the fixtures:
//   dart run tool/gen_parity_fixtures.dart
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:seatwise/engine/route_sampler.dart';
import 'package:seatwise/engine/seat_engine.dart';
import 'package:seatwise/models/attraction.dart';
import 'package:seatwise/models/geo_coord.dart';
import 'package:seatwise/models/route_data.dart';
import 'package:seatwise/models/weather_point.dart';

GeoCoord _coord(Map<String, dynamic> j) =>
    GeoCoord(lat: (j['lat'] as num).toDouble(), lng: (j['lng'] as num).toDouble());

void main() {
  final fixtures = jsonDecode(
    File('functions/test/fixtures/engine_parity.json').readAsStringSync(),
  ) as Map<String, dynamic>;

  for (final raw in fixtures['engine'] as List<dynamic>) {
    final c = raw as Map<String, dynamic>;
    test('engine matches the saved reference: ${c['name']}', () {
      final input = c['input'] as Map<String, dynamic>;
      final route = RouteData(
        polyline: [
          for (final p in input['polyline'] as List<dynamic>)
            _coord(p as Map<String, dynamic>),
        ],
        distanceMeters: (input['distanceMeters'] as num).toDouble(),
        durationSeconds: (input['durationSeconds'] as num).toDouble(),
      );
      final rec = const SeatEngine().recommend(
        RecommendationInput(
          segments: const RouteSampler().sample(route),
          departure: DateTime.parse(input['departureIso'] as String),
          weatherSamples: [
            for (final w in input['weather'] as List<dynamic>)
              WeatherPoint.fromJson(w as Map<String, dynamic>),
          ],
          attractions: [
            for (final a in input['attractions'] as List<dynamic>)
              Attraction(
                name: (a as Map<String, dynamic>)['name'] as String,
                location: _coord(a['location'] as Map<String, dynamic>),
                category: a['category'] as String,
                prominence: (a['prominence'] as num?)?.toDouble(),
              ),
          ],
          distanceMeters: route.distanceMeters,
          durationSeconds: route.durationSeconds,
          preferShade: input['preferShade'] as bool,
        ),
      );

      final e = c['expected'] as Map<String, dynamic>;
      expect(rec.recommendedSide.name, e['recommendedSide']);
      expect(rec.confidence, closeTo((e['confidence'] as num).toDouble(), 1e-9));
      final left = e['leftScores'] as Map<String, dynamic>;
      expect(rec.leftScores.total, closeTo((left['total'] as num).toDouble(), 1e-9));
      expect(rec.leftScores.comfort, closeTo((left['comfort'] as num).toDouble(), 1e-9));
      final right = e['rightScores'] as Map<String, dynamic>;
      expect(rec.rightScores.total, closeTo((right['total'] as num).toDouble(), 1e-9));
      expect(rec.sunOnRightFraction, closeTo((e['sunOnRightFraction'] as num).toDouble(), 1e-9));
      expect(rec.headline, e['headline']);
      expect(rec.reasons, (e['reasons'] as List<dynamic>).cast<String>());
      expect(
        rec.attractions.map((a) => '${a.name}:${a.side.name}').toList(),
        [
          for (final a in e['attractions'] as List<dynamic>)
            '${(a as Map<String, dynamic>)['name']}:${a['side']}',
        ],
      );
    });
  }
}
