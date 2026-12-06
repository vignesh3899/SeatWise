import 'package:flutter_test/flutter_test.dart';
import 'package:seatwise/utils/formatters.dart';

void main() {
  final now = DateTime.utc(2026, 1, 1, 12);

  test('ago formats recent and older times', () {
    expect(
      Formatters.ago(now.subtract(const Duration(seconds: 10)), now: now),
      'just now',
    );
    expect(
      Formatters.ago(now.subtract(const Duration(minutes: 12)), now: now),
      '12 min ago',
    );
    expect(
      Formatters.ago(now.subtract(const Duration(hours: 3)), now: now),
      '3 h ago',
    );
    expect(
      Formatters.ago(now.subtract(const Duration(days: 2)), now: now),
      '2 d ago',
    );
  });

  test('duration and distance helpers', () {
    expect(Formatters.duration(const Duration(minutes: 135)), '2h 15m');
    expect(Formatters.duration(const Duration(minutes: 45)), '45m');
    expect(Formatters.distanceKm(450), '450 m');
    expect(Formatters.distanceKm(12400), '12 km');
    expect(Formatters.distanceKm(4200), '4.2 km');
  });
}
