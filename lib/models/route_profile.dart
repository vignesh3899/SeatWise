import 'package:equatable/equatable.dart';

enum Curviness {
  gentle('Mostly straight'),
  moderate('Some bends'),
  winding('Winding');

  const Curviness(this.label);
  final String label;
}

/// Facts about a route that drive seat advice and night-safety messaging.
/// Everything here is computed from the route geometry and the departure time;
/// no road-surface or live traffic data is involved.
class RouteProfile extends Equatable {
  const RouteProfile({
    required this.distanceMeters,
    required this.durationSeconds,
    required this.turnDegreesPerKm,
    required this.sharpCurveCount,
    required this.curviness,
    required this.leftSunShare,
    required this.rightSunShare,
    required this.sunStrength,
    required this.nightFraction,
    this.firstDarkAt,
    this.lastDarkAt,
  });

  final double distanceMeters;
  final double durationSeconds;

  /// Sum of heading changes per kilometre; higher means more winding.
  final double turnDegreesPerKm;

  /// Number of tight bends (>= 40 degrees within roughly 300 m).
  final int sharpCurveCount;
  final Curviness curviness;

  /// Share (0..1) of the total sun load that lands on each side. Both are 0.5
  /// when there is no meaningful sun (night trip).
  final double leftSunShare;
  final double rightSunShare;

  /// 0..1 how much strong daytime sun the trip sees. Near 0 = night/dusk.
  final double sunStrength;

  /// Fraction (0..1) of the route length travelled after dark.
  final double nightFraction;

  final DateTime? firstDarkAt;
  final DateTime? lastDarkAt;

  Duration get duration => Duration(seconds: durationSeconds.round());

  double get distanceKm => distanceMeters / 1000.0;

  bool get hasNightPortion => nightFraction > 0.02;

  /// 0..1 curve intensity used by the seat advisor.
  double get curveFactor => (turnDegreesPerKm / 60.0).clamp(0.0, 1.0);

  @override
  List<Object?> get props => [
        distanceMeters,
        durationSeconds,
        turnDegreesPerKm,
        sharpCurveCount,
        leftSunShare,
        rightSunShare,
        sunStrength,
        nightFraction,
      ];
}
