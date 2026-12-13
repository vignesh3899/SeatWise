// Generates functions/test/fixtures/engine_parity.json from the Dart engine,
// which is the reference implementation. The TypeScript Cloud Function engine
// must reproduce these results (see functions/test/parity.test.ts), and the
// Dart test test/engine/engine_parity_test.dart guards against the Dart engine
// drifting from the saved results unnoticed.
//
// Regenerate (only when you INTEND to change engine behaviour, in BOTH engines):
//   dart run tool/gen_parity_fixtures.dart
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:seatwise/core/constants.dart';
import 'package:seatwise/core/route_math.dart';
import 'package:seatwise/engine/forecast_selector.dart';
import 'package:seatwise/engine/route_sampler.dart';
import 'package:seatwise/engine/seat_engine.dart';
import 'package:seatwise/engine/sun_calculator.dart';
import 'package:seatwise/models/attraction.dart';
import 'package:seatwise/models/geo_coord.dart';
import 'package:seatwise/models/route_data.dart';
import 'package:seatwise/models/weather_point.dart';

Map<String, double> _c(GeoCoord c) => {'lat': c.lat, 'lng': c.lng};

/// Deterministic pseudo-random numbers so fixtures never change by accident.
class _Lcg {
  _Lcg(this.state);
  int state;
  double next() {
    state = (state * 1103515245 + 12345) & 0x7fffffff;
    return state / 0x7fffffff;
  }
}

List<GeoCoord> _line(double lat, double lng, double dLat, double dLng, int n) =>
    [for (var i = 0; i <= n; i++) GeoCoord(lat: lat + dLat * i, lng: lng + dLng * i)];

List<GeoCoord> _winding() {
  final pts = <GeoCoord>[];
  var lat = 11.40;
  var lng = 76.70;
  for (var i = 0; i < 120; i++) {
    pts.add(GeoCoord(lat: lat, lng: lng));
    final a = i * 0.45;
    lat += 0.0011 * math.cos(a) + 0.0006;
    lng += 0.0011 * math.sin(a) + 0.0004;
  }
  return pts;
}

Map<String, dynamic> _engineCase(
  String name,
  List<GeoCoord> polyline,
  double durationSeconds,
  DateTime departure,
  List<WeatherPoint> weather,
  List<Attraction> attractions,
  bool preferShade,
) {
  final distance = RouteMath.length(polyline);
  final route = RouteData(
    polyline: polyline,
    distanceMeters: distance,
    durationSeconds: durationSeconds,
  );
  final segments = const RouteSampler().sample(route);
  final rec = const SeatEngine().recommend(
    RecommendationInput(
      segments: segments,
      departure: departure,
      weatherSamples: weather,
      attractions: attractions,
      distanceMeters: distance,
      durationSeconds: durationSeconds,
      preferShade: preferShade,
    ),
  );
  return {
    'name': name,
    'input': {
      'polyline': [for (final p in polyline) _c(p)],
      'distanceMeters': distance,
      'durationSeconds': durationSeconds,
      'departureIso': departure.toUtc().toIso8601String(),
      'weather': [for (final w in weather) w.toJson()],
      'attractions': [
        for (final a in attractions)
          {
            'name': a.name,
            'location': _c(a.location),
            'category': a.category,
            'prominence': a.prominence,
            'side': 'either',
            'distanceFromRouteMeters': 0,
          },
      ],
      'preferShade': preferShade,
    },
    'segments': [
      for (final s in segments)
        {
          'start': _c(s.start),
          'end': _c(s.end),
          'headingDegrees': s.headingDegrees,
          'lengthMeters': s.lengthMeters,
          'cumulativeSeconds': s.cumulativeSeconds,
        },
    ],
    'expected': {
      'recommendedSide': rec.recommendedSide.name,
      'confidence': rec.confidence,
      'leftScores': {
        'comfort': rec.leftScores.comfort,
        'scenic': rec.leftScores.scenic,
        'weather': rec.leftScores.weather,
        'total': rec.leftScores.total,
      },
      'rightScores': {
        'comfort': rec.rightScores.comfort,
        'scenic': rec.rightScores.scenic,
        'weather': rec.rightScores.weather,
        'total': rec.rightScores.total,
      },
      'sunOnRightFraction': rec.sunOnRightFraction,
      'crowdLevel': rec.crowdLevel,
      'etaSeconds': rec.etaSeconds,
      'headline': rec.headline,
      'reasons': rec.reasons,
      'attractions': [
        for (final a in rec.attractions)
          {
            'name': a.name,
            'side': a.side.name,
            'distanceFromRouteMeters': a.distanceFromRouteMeters,
            'prominence': a.prominence,
          },
      ],
    },
  };
}

List<Attraction> _attractionsAround(List<GeoCoord> line, int n, int seed) {
  final r = _Lcg(seed);
  return [
    for (var i = 0; i < n; i++)
      () {
        final base = line[(r.next() * (line.length - 1)).floor()];
        return Attraction(
          name: 'Place $i',
          location: GeoCoord(
            lat: base.lat + (r.next() - 0.5) * 0.04,
            lng: base.lng + (r.next() - 0.5) * 0.04,
          ),
          category: i.isEven ? 'viewpoint' : 'peak',
          prominence: 1 + r.next() * 4,
        );
      }(),
  ];
}

void main() {
  const clear = WeatherPoint(
    temperatureC: 28, cloudPercent: 5, condition: 'Clear', description: 'clear sky', icon: '01d',
  );
  const cloudy = WeatherPoint(
    temperatureC: 22, cloudPercent: 85, condition: 'Clouds', description: 'overcast', icon: '04d',
  );
  final rainy = WeatherPoint(
    temperatureC: 20, cloudPercent: 95, condition: 'Rain', description: 'rain', icon: '10d',
    rainMmPerHour: 2.5, source: WeatherSource.forecast,
    forecastAt: DateTime.utc(2026, 3, 1, 9),
  );

  final east = _line(12.9, 77.0, 0, 0.012, 30);
  final west = _line(13.0, 78.0, 0.0008, -0.011, 40);
  final northBend = _line(10.0, 76.0, 0.011, 0.002, 35);
  final winding = _winding();

  final engineCases = <Map<String, dynamic>>[
    _engineCase('noon-east-clear', east, 3000, DateTime.utc(2026, 3, 1, 6, 30), [clear, clear], _attractionsAround(east, 8, 1), true),
    _engineCase('morning-west-prefer-sun', west, 4200, DateTime.utc(2026, 3, 1, 1, 30), [clear], _attractionsAround(west, 10, 2), false),
    _engineCase('night-north', northBend, 3600, DateTime.utc(2026, 3, 1, 18, 0), const [], _attractionsAround(northBend, 6, 3), true),
    _engineCase('afternoon-winding-rain', winding, 5400, DateTime.utc(2026, 3, 1, 9, 0), [cloudy, rainy, rainy], _attractionsAround(winding, 14, 4), true),
    _engineCase('no-attractions-no-weather', east, 2400, DateTime.utc(2026, 6, 21, 5, 0), const [], const [], true),
  ];

  final sun = <Map<String, dynamic>>[];
  for (final t in [
    DateTime.utc(2026, 3, 1, 0, 30),
    DateTime.utc(2026, 3, 1, 6, 0),
    DateTime.utc(2026, 6, 21, 12, 0),
    DateTime.utc(2026, 12, 21, 9, 15),
    DateTime.utc(2026, 9, 23, 23, 45),
  ]) {
    for (final c in const [
      GeoCoord(lat: 12.97, lng: 77.59),
      GeoCoord(lat: 51.5, lng: -0.12),
      GeoCoord(lat: -33.87, lng: 151.2),
    ]) {
      final p = SunCalculator.position(t, c);
      sun.add({
        'timeIso': t.toIso8601String(),
        'coord': _c(c),
        'azimuth': p.azimuthDegrees,
        'altitude': p.altitudeDegrees,
      });
    }
  }

  final sampling = <Map<String, dynamic>>[];
  for (final line in [east, winding]) {
    final cum = RouteMath.cumulativeDistances(line);
    sampling.add({
      'polyline': [for (final p in line) _c(p)],
      'count': 4,
      'points': [
        for (var i = 0; i < 4; i++)
          {
            'fraction': i / 3,
            'point': _c(RouteMath.pointAtDistance(line, cum, cum.last * i / 3)),
          },
      ],
    });
  }

  Map<String, dynamic> slot(DateTime t, double temp, String main, double clouds, [double? rain3h]) => {
        'dt': t.millisecondsSinceEpoch ~/ 1000,
        'main': {'temp': temp},
        'clouds': {'all': clouds},
        'weather': [{'main': main, 'description': main.toLowerCase(), 'icon': '01d'}],
        if (rain3h != null) 'rain': {'3h': rain3h},
      };
  final forecastJson = {
    'list': [
      slot(DateTime.utc(2026, 3, 2, 0), 18, 'Clear', 5),
      slot(DateTime.utc(2026, 3, 2, 3), 21, 'Clouds', 60),
      slot(DateTime.utc(2026, 3, 2, 6), 25, 'Rain', 95, 4.5),
    ],
  };
  final forecast = <Map<String, dynamic>>[];
  for (final t in [
    DateTime.utc(2026, 3, 2, 1, 0),
    DateTime.utc(2026, 3, 2, 4, 40),
    DateTime.utc(2026, 3, 2, 5, 59),
    DateTime.utc(2026, 3, 2, 12, 0),
    DateTime.utc(2026, 3, 5, 0, 0),
  ]) {
    final w = ForecastSelector.pick(forecastJson, t);
    forecast.add({
      'targetIso': t.toIso8601String(),
      'expected': w == null
          ? null
          : {
              'temperatureC': w.temperatureC,
              'cloudPercent': w.cloudPercent,
              'condition': w.condition,
              'rainMmPerHour': w.rainMmPerHour,
              'forecastAt': w.forecastAt!.toUtc().toIso8601String(),
            },
    });
  }

  final out = {
    'note': 'Generated by tool/gen_parity_fixtures.dart from the Dart engine. Do not edit by hand.',
    'constants': {
      'sideAmbiguityMeters': AppConstants.sideAmbiguityMeters,
    },
    'sun': sun,
    'sampling': sampling,
    'forecastJson': forecastJson,
    'forecast': forecast,
    'engine': engineCases,
  };

  final file = File('functions/test/fixtures/engine_parity.json');
  file.createSync(recursive: true);
  file.writeAsStringSync('${const JsonEncoder.withIndent(' ').convert(out)}\n');
  stdout.writeln('Wrote ${file.path} (${engineCases.length} engine cases).');
}
