import 'package:equatable/equatable.dart';

import 'geo_coord.dart';

/// What an ETA is based on, so the UI can say how trustworthy it is.
enum EtaBasis {
  /// Only the route's typical driving time (no GPS speed yet).
  planned('Typical drive time'),

  /// Blend of planned time and the current GPS speed.
  recentSpeed('Planned time and current speed'),

  /// Average pace over the journey so far (includes stops).
  journeyPace('Your pace so far');

  const EtaBasis(this.label);
  final String label;
}

/// A snapshot of progress along the planned route.
class JourneyProgress extends Equatable {
  const JourneyProgress({
    required this.position,
    required this.fixTime,
    required this.distanceAlongMeters,
    required this.totalMeters,
    required this.offRouteMeters,
    required this.isOffRoute,
    required this.estimatedArrival,
    required this.remainingDuration,
    required this.hasArrived,
    this.speedMetersPerSecond,
    this.etaBasis = EtaBasis.planned,
  });

  final GeoCoord position;
  final DateTime fixTime;
  final double distanceAlongMeters;
  final double totalMeters;
  final double offRouteMeters;
  final bool isOffRoute;
  final DateTime estimatedArrival;
  final Duration remainingDuration;
  final bool hasArrived;

  /// Smoothed speed in m/s, or null before enough movement was seen.
  final double? speedMetersPerSecond;

  /// What [estimatedArrival] is based on. Never traffic-aware.
  final EtaBasis etaBasis;

  double get remainingMeters =>
      (totalMeters - distanceAlongMeters).clamp(0.0, totalMeters);

  double get fractionComplete => totalMeters <= 0
      ? 0
      : (distanceAlongMeters / totalMeters).clamp(0.0, 1.0);

  @override
  List<Object?> get props => [
        position,
        fixTime,
        distanceAlongMeters,
        offRouteMeters,
        estimatedArrival,
        hasArrived,
      ];
}

/// A person the traveller can send journey updates to. Stored only on the
/// device; never uploaded.
class TrustedContact extends Equatable {
  const TrustedContact({required this.name, required this.phone});

  final String name;
  final String phone;

  /// Strips spaces, dashes and brackets so the number is dialable.
  static String normalizePhone(String value) =>
      value.replaceAll(RegExp(r'[\s\-()]'), '');

  /// Returns an error message, or null when [value] looks like a phone number.
  static String? validatePhone(String value) {
    final digits = normalizePhone(value);
    if (!RegExp(r'^\+?[0-9]{7,15}$').hasMatch(digits)) {
      return 'Enter a valid phone number (7-15 digits, optional + prefix).';
    }
    return null;
  }

  Map<String, dynamic> toJson() => {'name': name, 'phone': phone};

  factory TrustedContact.fromJson(Map<String, dynamic> json) => TrustedContact(
        name: json['name'] as String? ?? '',
        phone: json['phone'] as String? ?? '',
      );

  @override
  List<Object?> get props => [name, phone];
}
