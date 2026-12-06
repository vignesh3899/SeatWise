import 'package:flutter_test/flutter_test.dart';
import 'package:seatwise/models/geo_coord.dart';
import 'package:seatwise/models/live_journey.dart';
import 'package:seatwise/utils/journey_share.dart';

JourneyProgress _progress({bool arrived = false}) => JourneyProgress(
      position: const GeoCoord(lat: 12.97161, lng: 77.59456),
      fixTime: DateTime.utc(2026, 1, 1, 8),
      distanceAlongMeters: 30000,
      totalMeters: 100000,
      offRouteMeters: 5,
      isOffRoute: false,
      estimatedArrival: DateTime.utc(2026, 1, 1, 10),
      remainingDuration: const Duration(hours: 2),
      hasArrived: arrived,
    );

void main() {
  test('map link is a plain https URL with the coordinates', () {
    final link = JourneyShare.mapLink(
      const GeoCoord(lat: 12.97161, lng: 77.59456),
    );
    expect(
      link.startsWith(
        'https://www.openstreetmap.org/?mlat=12.97161&mlon=77.59456',
      ),
      isTrue,
    );
  });

  test('message includes progress, estimate wording, link and snapshot notice',
      () {
    final m = JourneyShare.message(
      routeTitle: 'Bengaluru → Mysuru',
      progress: _progress(),
    );
    expect(m.contains('Bengaluru → Mysuru'), isTrue);
    expect(m.contains('Progress: 30%'), isTrue);
    expect(m.contains('(estimate'), isTrue);
    expect(m.contains('openstreetmap.org'), isTrue);
    expect(m.contains('not live tracking'), isTrue);
  });

  test('arrived journeys say so instead of an ETA', () {
    final m = JourneyShare.message(
      routeTitle: 'A → B',
      progress: _progress(arrived: true),
    );
    expect(m.contains('I have arrived'), isTrue);
    expect(m.contains('Estimated arrival'), isFalse);
  });

  test('without a fix it admits the position is unknown', () {
    final m = JourneyShare.message(routeTitle: 'A → B', progress: null);
    expect(m.contains('not available yet'), isTrue);
    expect(m.contains('openstreetmap'), isFalse);
  });
}
