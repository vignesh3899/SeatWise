/// What is remembered about a live journey so it can be resumed after the app
/// was closed or killed. Stored on the device only; the polyline is NOT stored
/// (it is fetched again), and positions are never kept.
class JourneySession {
  const JourneySession({
    required this.title,
    required this.originLat,
    required this.originLng,
    required this.destinationLat,
    required this.destinationLng,
    required this.departureMillis,
    required this.durationSeconds,
    required this.distanceMeters,
    required this.recommendationJson,
    required this.savedAtMillis,
    this.lastAlongMeters = 0,
  });

  final String title;
  final double originLat;
  final double originLng;
  final double destinationLat;
  final double destinationLng;
  final int departureMillis;
  final double durationSeconds;
  final double distanceMeters;
  final Map<String, dynamic> recommendationJson;
  final int savedAtMillis;
  final double lastAlongMeters;

  /// Sessions older than this are discarded instead of offered for resuming.
  static const Duration maxAge = Duration(hours: 24);

  bool isFresh(DateTime now) =>
      now.millisecondsSinceEpoch - savedAtMillis <= maxAge.inMilliseconds;

  JourneySession copyWith({int? savedAtMillis, double? lastAlongMeters}) {
    return JourneySession(
      title: title,
      originLat: originLat,
      originLng: originLng,
      destinationLat: destinationLat,
      destinationLng: destinationLng,
      departureMillis: departureMillis,
      durationSeconds: durationSeconds,
      distanceMeters: distanceMeters,
      recommendationJson: recommendationJson,
      savedAtMillis: savedAtMillis ?? this.savedAtMillis,
      lastAlongMeters: lastAlongMeters ?? this.lastAlongMeters,
    );
  }

  Map<String, dynamic> toJson() => {
        'title': title,
        'originLat': originLat,
        'originLng': originLng,
        'destinationLat': destinationLat,
        'destinationLng': destinationLng,
        'departureMillis': departureMillis,
        'durationSeconds': durationSeconds,
        'distanceMeters': distanceMeters,
        'recommendation': recommendationJson,
        'savedAtMillis': savedAtMillis,
        'lastAlongMeters': lastAlongMeters,
      };

  /// Returns null for anything missing or malformed (never throws), so a
  /// corrupted entry simply means "nothing to resume".
  static JourneySession? tryParse(Object? raw) {
    if (raw is! Map<String, dynamic>) return null;
    double? d(String k) => (raw[k] as num?)?.toDouble();
    final rec = raw['recommendation'];
    final title = raw['title'];
    final originLat = d('originLat');
    final originLng = d('originLng');
    final destinationLat = d('destinationLat');
    final destinationLng = d('destinationLng');
    final dep = (raw['departureMillis'] as num?)?.toInt();
    final saved = (raw['savedAtMillis'] as num?)?.toInt();
    if (rec is! Map<String, dynamic> ||
        title is! String ||
        originLat == null ||
        originLng == null ||
        destinationLat == null ||
        destinationLng == null ||
        dep == null ||
        saved == null) {
      return null;
    }
    return JourneySession(
      title: title,
      originLat: originLat,
      originLng: originLng,
      destinationLat: destinationLat,
      destinationLng: destinationLng,
      departureMillis: dep,
      durationSeconds: d('durationSeconds') ?? 0,
      distanceMeters: d('distanceMeters') ?? 0,
      recommendationJson: rec,
      savedAtMillis: saved,
      lastAlongMeters: d('lastAlongMeters') ?? 0,
    );
  }
}
