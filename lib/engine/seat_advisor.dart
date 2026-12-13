import 'dart:math' as math;

import '../core/constants.dart';
import '../models/route_profile.dart';
import '../models/seat_advice.dart';
import '../models/seat_layout.dart';
import '../models/seat_preferences.dart';
import '../models/seat_recommendation.dart';
import '../utils/formatters.dart';

/// Scores every seat of a generic bus layout for sleeping, motion comfort or a
/// traveller's saved preferences.
///
/// IMPORTANT: this is a transparent rule-of-thumb model, not a measurement.
/// It encodes widely-given travel-comfort advice (seats near the middle of the
/// vehicle ride smoother, the rear sways and bounces most, a window view of
/// the horizon helps with motion sickness, and so on) combined with the sun and
/// curve data computed from the actual route. It does not know the operator's
/// real seat map, suspension or road surface, and the UI says so.
class SeatAdvisor {
  const SeatAdvisor();

  /// All seats, best first. Ties break toward window seats, then front rows.
  List<SeatAdvice> adviseAll({
    required BusLayout layout,
    required RouteProfile profile,
    required SeatGoal goal,
    SeatPreferences preferences = const SeatPreferences(),
    SeatRecommendation? recommendation,
  }) {
    final advice = [
      for (final seat in layout.seats)
        _adviseSeat(seat, profile, goal, preferences, recommendation),
    ];
    advice.sort((a, b) {
      final byScore = b.score.compareTo(a.score);
      if (byScore != 0) return byScore;
      if (a.seat.isWindow != b.seat.isWindow) return a.seat.isWindow ? -1 : 1;
      final byRow = a.seat.row.compareTo(b.seat.row);
      if (byRow != 0) return byRow;
      return a.seat.columnFromLeft.compareTo(b.seat.columnFromLeft);
    });
    return advice;
  }

  List<SeatAdvice> advise({
    required BusLayout layout,
    required RouteProfile profile,
    required SeatGoal goal,
    SeatPreferences preferences = const SeatPreferences(),
    SeatRecommendation? recommendation,
    int topN = 3,
  }) {
    return adviseAll(
      layout: layout,
      profile: profile,
      goal: goal,
      preferences: preferences,
      recommendation: recommendation,
    ).take(topN).toList();
  }

  // ---------------------------------------------------------------------------

  SeatAdvice _adviseSeat(
    Seat seat,
    RouteProfile profile,
    SeatGoal goal,
    SeatPreferences prefs,
    SeatRecommendation? rec,
  ) {
    final _Scored scored = switch (goal) {
      SeatGoal.sleep => _sleep(seat, profile),
      SeatGoal.motion => _motion(seat, profile),
      SeatGoal.personal => _personal(seat, profile, prefs, rec),
    };
    return SeatAdvice(
      seat: seat,
      goal: goal,
      score: (scored.score * 100).clamp(0.0, 100.0),
      factors: scored.factors,
    );
  }

  // --- Individual components (each returns 0..1 plus an explanation) ----------

  _Part _window(Seat seat) {
    if (seat.isWindow) {
      return const _Part(
        'Window seat',
        1.0,
        'A window gives you something to lean on and a view of the horizon.',
      );
    }
    return const _Part(
      'Aisle seat',
      0.25,
      'No window to lean on, and the horizon is harder to see.',
    );
  }

  _Part _sun(Seat seat, RouteProfile profile) {
    if (profile.sunStrength < 0.05) {
      return const _Part(
        'Sun exposure',
        0.5,
        'The trip is mostly after dark, so the sunny side does not matter.',
      );
    }
    // A seat in the middle of a back bench belongs to neither side.
    final onMySide = switch (seat.side) {
      SeatSide.left => profile.leftSunShare,
      SeatSide.right => profile.rightSunShare,
      SeatSide.either => 0.5,
    };
    final strength = (profile.sunStrength / 0.3).clamp(0.0, 1.0);
    var score = 0.5 + (0.5 - onMySide) * strength;
    // Aisle seats are partly shaded by the window seat and curtains.
    if (!seat.isWindow) score = 0.5 + (score - 0.5) * 0.5;

    final side = seat.side.label.toLowerCase();
    final String detail;
    if (onMySide <= 0.4) {
      detail = 'The $side side gets only about ${_pct(onMySide)} of the sun, '
          'the shadier side.';
    } else if (onMySide >= 0.6) {
      detail = 'The $side side gets about ${_pct(onMySide)} of the sun, '
          'the sunnier side.';
    } else {
      detail = 'Sun is shared fairly evenly between both sides.';
    }
    return _Part('Sun exposure', score.clamp(0.0, 1.0), detail);
  }

  _Part _scenic(Seat seat, SeatRecommendation? rec) {
    if (rec == null) {
      return const _Part('Scenery', 0.5, 'No scenery data for this route.');
    }
    final sideScore = switch (seat.side) {
          SeatSide.left => rec.leftScores.scenic,
          SeatSide.right => rec.rightScores.scenic,
          SeatSide.either => 50.0,
        } /
        100.0;
    final score = 0.5 + (sideScore - 0.5) * (seat.isWindow ? 1.0 : 0.5);
    final side = seat.side.label.toLowerCase();
    final String detail;
    if (rec.attractions.isEmpty || (sideScore - 0.5).abs() < 0.1) {
      detail = 'No clear scenic advantage to either side on this route.';
    } else if (sideScore > 0.5) {
      detail = 'More of the sights along the route are on the $side.';
    } else {
      detail = 'More of the sights along the route are on the other side.';
    }
    return _Part('Scenery', score.clamp(0.0, 1.0), detail);
  }

  /// Ride smoothness: best around 45% of the bus length (roughly between the
  /// axles), worse towards the front overhang and much worse at the rear.
  double _ride(Seat seat) =>
      1.0 - ((seat.rowFraction - 0.45).abs() / 0.55).clamp(0.0, 1.0);

  _Scored _sleep(Seat seat, RouteProfile profile) {
    final rf = seat.rowFraction;

    final ride = _ride(seat);
    final rideDetail = rf > 0.65
        ? 'Rear seats bounce and sway the most, which breaks up sleep.'
        : rf < 0.15
            ? 'The very front is near the driver and door, with more '
                'lights and stops.'
            : 'Seats near the middle of the bus ride the smoothest.';

    final window = _window(seat);

    final sun = profile.sunStrength < 0.05
        ? const _Part(
            'Sun / glare',
            0.8,
            'Mostly dark, so no sun in your face.',
          )
        : _sun(seat, profile);

    final double noise = rf < 0.12 ? 0.3 : (rf > 0.8 ? 0.4 : 1.0);
    final noiseDetail = rf < 0.12
        ? 'Front rows get driver announcements, door noise and cabin lights.'
        : rf > 0.8
            ? 'Rear rows are closest to the engine on many buses.'
            : 'Away from the door and engine, so it is quieter here.';

    final routeFactor = 1.0 - 0.35 * profile.curveFactor;

    final base =
        0.30 * ride + 0.25 * window.score + 0.25 * sun.score + 0.20 * noise;
    final score = (base * routeFactor).clamp(0.0, 1.0);

    final routeDetail = switch (profile.curviness) {
      Curviness.gentle =>
        'The route is mostly straight, which is good for sleeping.',
      Curviness.moderate =>
        'Some bends on the route may wake you now and then.',
      Curviness.winding =>
        'The route is winding (${profile.sharpCurveCount} sharp bends), so '
            'expect broken sleep in any seat.',
    };

    return _Scored(score, [
      SeatFactor(label: 'Ride smoothness', score: ride, detail: rideDetail),
      SeatFactor(
        label: window.label,
        score: window.score,
        detail: window.detail,
      ),
      SeatFactor(label: sun.label, score: sun.score, detail: sun.detail),
      SeatFactor(label: 'Noise & light', score: noise, detail: noiseDetail),
      SeatFactor(
        label: 'Road curves',
        score: routeFactor,
        detail: routeDetail,
      ),
      SeatFactor(
        label: 'Trip length',
        score: 0.5,
        detail: _tripLengthNote(profile),
      ),
    ]);
  }

  _Scored _motion(Seat seat, RouteProfile profile) {
    final rf = seat.rowFraction;

    var penalty = 0.7 * rf;
    if (rf > 0.65) penalty += 0.3 * (rf - 0.65) / 0.35;
    if (!seat.isWindow) penalty += 0.2;
    penalty = penalty.clamp(0.0, 1.0);

    final durationFactor = (profile.durationSeconds / 3600.0).clamp(0.4, 1.0);
    final risk = (0.15 + 0.85 * profile.curveFactor) * durationFactor;
    final score = (1.0 - risk * (0.3 + 0.7 * penalty)).clamp(0.0, 1.0);

    final rowScore =
        1.0 - (0.7 * rf + (rf > 0.65 ? 0.3 * (rf - 0.65) / 0.35 : 0));
    final rowDetail = rf <= 0.4
        ? 'Front-half seats feel less side-to-side sway and bounce.'
        : rf > 0.65
            ? 'Rear seats sway and bounce the most, the worst place for '
                'motion sickness.'
            : 'Mid-bus seats are a fair compromise.';

    final window = seat.isWindow
        ? const _Part(
            'Horizon view',
            1.0,
            'A window seat lets you watch the horizon, which helps most '
                'people with motion sickness.',
          )
        : const _Part(
            'Horizon view',
            0.3,
            'Harder to see the horizon from an aisle seat.',
          );

    final curveDetail = switch (profile.curviness) {
      Curviness.gentle =>
        'The route is mostly straight, so sickness risk is low.',
      Curviness.moderate =>
        'Some bends (${profile.sharpCurveCount} sharp), so sickness risk is moderate.',
      Curviness.winding =>
        'Winding route with ${profile.sharpCurveCount} sharp bends, so '
            'sickness risk is high. Sit as far forward as you can.',
    };

    return _Scored(score, [
      SeatFactor(
        label: 'Position in the bus',
        score: rowScore.clamp(0.0, 1.0),
        detail: rowDetail,
      ),
      SeatFactor(
        label: window.label,
        score: window.score,
        detail: window.detail,
      ),
      SeatFactor(
        label: 'Road curves',
        score: (1.0 - risk).clamp(0.0, 1.0),
        detail: curveDetail,
      ),
    ]);
  }

  _Scored _personal(
    Seat seat,
    RouteProfile profile,
    SeatPreferences prefs,
    SeatRecommendation? rec,
  ) {
    final parts = <_Weighted>[];

    if (prefs.hasAny) {
      if (prefs.windowSeat) {
        final p = _window(seat);
        parts.add(_Weighted(1, 'Window seat', p.score, p.detail));
      }
      if (prefs.lessSunlight) {
        final p = _sun(seat, profile);
        parts.add(_Weighted(1, 'Less sunlight', p.score, p.detail));
      }
      if (prefs.scenicViews) {
        final p = _scenic(seat, rec);
        parts.add(_Weighted(1, 'Scenic views', p.score, p.detail));
      }
      if (prefs.sleepingComfort) {
        final s = _sleep(seat, profile);
        parts.add(_Weighted(1, 'Sleeping comfort', s.score, _topNote(s)));
      }
      if (prefs.reducedMotionSickness) {
        final m = _motion(seat, profile);
        parts.add(_Weighted(1, 'Less motion sickness', m.score, _topNote(m)));
      }
    } else {
      // No saved preferences yet: fall back to a balanced default.
      final sun = _sun(seat, profile);
      final scenic = _scenic(seat, rec);
      final motion = _motion(seat, profile);
      final window = _window(seat);
      parts
        ..add(_Weighted(0.3, 'Sun exposure', sun.score, sun.detail))
        ..add(_Weighted(0.2, 'Scenery', scenic.score, scenic.detail))
        ..add(_Weighted(0.3, 'Motion comfort', motion.score, _topNote(motion)))
        ..add(_Weighted(0.2, 'Window seat', window.score, window.detail));
    }

    final totalWeight = parts.fold<double>(0, (sum, p) => sum + p.weight);
    final score = totalWeight <= 0
        ? 0.5
        : parts.fold<double>(0, (sum, p) => sum + p.weight * p.score) /
            totalWeight;

    return _Scored(
      score.clamp(0.0, 1.0),
      [
        for (final p in parts)
          SeatFactor(label: p.label, score: p.score, detail: p.detail),
      ],
    );
  }

  /// Short explanation for a composite component: the weakest factor if the
  /// seat is poor on it, otherwise the strongest.
  String _topNote(_Scored scored) {
    final sorted = [...scored.factors]
      ..sort((a, b) => a.score.compareTo(b.score));
    if (scored.score < 0.5) return sorted.first.detail;
    return sorted.last.detail;
  }

  String _tripLengthNote(RouteProfile profile) {
    final d = Formatters.duration(profile.duration);
    if (profile.durationSeconds < 5400) {
      return 'It is a short trip ($d), so sleeping is probably not a priority.';
    }
    if (profile.durationSeconds > 5 * 3600) {
      return 'Long trip ($d): a comfortable lean-and-sleep seat matters more.';
    }
    return 'Trip length is about $d.';
  }

  String _pct(double v) => '${(math.max(0.0, v) * 100).round()}%';
}

class _Part {
  const _Part(this.label, this.score, this.detail);
  final String label;
  final double score;
  final String detail;
}

class _Weighted {
  const _Weighted(this.weight, this.label, this.score, this.detail);
  final double weight;
  final String label;
  final double score;
  final String detail;
}

class _Scored {
  const _Scored(this.score, this.factors);
  final double score;
  final List<SeatFactor> factors;
}
