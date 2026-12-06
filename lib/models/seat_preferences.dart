import 'package:equatable/equatable.dart';

/// Saved seating preferences. Stored per user (Firestore `users/{uid}` field
/// `seatPreferences`) and cached on the device.
class SeatPreferences extends Equatable {
  const SeatPreferences({
    this.windowSeat = false,
    this.lessSunlight = false,
    this.scenicViews = false,
    this.sleepingComfort = false,
    this.reducedMotionSickness = false,
    this.layoutId = '2x2',
  });

  final bool windowSeat;
  final bool lessSunlight;
  final bool scenicViews;
  final bool sleepingComfort;
  final bool reducedMotionSickness;

  /// Preferred generic bus layout (see `BusLayout.all`).
  final String layoutId;

  bool get hasAny =>
      windowSeat ||
      lessSunlight ||
      scenicViews ||
      sleepingComfort ||
      reducedMotionSickness;

  SeatPreferences copyWith({
    bool? windowSeat,
    bool? lessSunlight,
    bool? scenicViews,
    bool? sleepingComfort,
    bool? reducedMotionSickness,
    String? layoutId,
  }) {
    return SeatPreferences(
      windowSeat: windowSeat ?? this.windowSeat,
      lessSunlight: lessSunlight ?? this.lessSunlight,
      scenicViews: scenicViews ?? this.scenicViews,
      sleepingComfort: sleepingComfort ?? this.sleepingComfort,
      reducedMotionSickness:
          reducedMotionSickness ?? this.reducedMotionSickness,
      layoutId: layoutId ?? this.layoutId,
    );
  }

  Map<String, dynamic> toJson() => {
        'windowSeat': windowSeat,
        'lessSunlight': lessSunlight,
        'scenicViews': scenicViews,
        'sleepingComfort': sleepingComfort,
        'reducedMotionSickness': reducedMotionSickness,
        'layoutId': layoutId,
      };

  factory SeatPreferences.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const SeatPreferences();
    return SeatPreferences(
      windowSeat: json['windowSeat'] as bool? ?? false,
      lessSunlight: json['lessSunlight'] as bool? ?? false,
      scenicViews: json['scenicViews'] as bool? ?? false,
      sleepingComfort: json['sleepingComfort'] as bool? ?? false,
      reducedMotionSickness: json['reducedMotionSickness'] as bool? ?? false,
      layoutId: json['layoutId'] as String? ?? '2x2',
    );
  }

  @override
  List<Object?> get props => [
        windowSeat,
        lessSunlight,
        scenicViews,
        sleepingComfort,
        reducedMotionSickness,
        layoutId,
      ];
}
