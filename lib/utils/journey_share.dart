import '../models/geo_coord.dart';
import '../models/live_journey.dart';
import 'formatters.dart';

/// Builds the text a traveller sends to trusted contacts.
///
/// It is a one-off snapshot the user chooses to send, containing a link to the
/// last known position. SeatWise never streams or stores the location.
class JourneyShare {
  JourneyShare._();

  /// A link anyone can open (no app needed) that shows [coord] on a map.
  static String mapLink(GeoCoord coord) =>
      'https://www.openstreetmap.org/?mlat=${coord.lat.toStringAsFixed(5)}'
      '&mlon=${coord.lng.toStringAsFixed(5)}'
      '#map=15/${coord.lat.toStringAsFixed(5)}/${coord.lng.toStringAsFixed(5)}';

  static String message({
    required String routeTitle,
    required JourneyProgress? progress,
    DateTime? now,
  }) {
    final sent = Formatters.time(now ?? DateTime.now());
    final b =
        StringBuffer('SeatWise journey update ($sent)\nTrip: $routeTitle\n');

    if (progress == null) {
      b.write('My live position is not available yet.');
      return b.toString();
    }

    if (progress.hasArrived) {
      b.writeln('Status: I have arrived.');
    } else {
      b
        ..writeln(
          'Progress: ${(progress.fractionComplete * 100).round()}% '
          '(${Formatters.distanceKm(progress.remainingMeters)} to go)',
        )
        ..writeln(
          'Estimated arrival: ${Formatters.time(progress.estimatedArrival)} '
          '(estimate, may change)',
        );
    }
    b
      ..writeln('Last known position: ${mapLink(progress.position)}')
      ..write(
        'Position as of ${Formatters.time(progress.fixTime)}. '
        'This is a one-time snapshot, not live tracking.',
      );
    return b.toString();
  }
}
