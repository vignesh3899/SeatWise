import 'package:flutter_test/flutter_test.dart';
import 'package:seatwise/core/constants.dart';
import 'package:seatwise/engine/seat_advisor.dart';
import 'package:seatwise/models/route_profile.dart';
import 'package:seatwise/models/seat_advice.dart';
import 'package:seatwise/models/seat_layout.dart';
import 'package:seatwise/models/seat_preferences.dart';

RouteProfile _profile({
  double curve = 10,
  double hours = 4,
  double leftSun = 0.5,
  double sunStrength = 0.6,
  double night = 0,
}) {
  return RouteProfile(
    distanceMeters: 200000,
    durationSeconds: hours * 3600,
    turnDegreesPerKm: curve,
    sharpCurveCount: curve > 50 ? 20 : 1,
    curviness: curve < 20
        ? Curviness.gentle
        : (curve < 60 ? Curviness.moderate : Curviness.winding),
    leftSunShare: leftSun,
    rightSunShare: 1 - leftSun,
    sunStrength: sunStrength,
    nightFraction: night,
  );
}

void main() {
  const advisor = SeatAdvisor();
  final layout = BusLayout.standard2x2;

  group('layout', () {
    test('2+2 layout has 44 seats with window seats on both sides', () {
      expect(layout.seats.length, 44);
      expect(layout.seats.where((s) => s.isWindow).length, 22);
      expect(layout.seats.first.label, '1A');
      expect(layout.seats.last.label, '11D');
      expect(layout.seats.first.side, SeatSide.left);
    });

    test('2+1 layout has one right-hand seat per row, which is a window', () {
      final l = BusLayout.luxury2x1;
      final right = l.seats.where((s) => s.side == SeatSide.right);
      expect(right.length, l.rows);
      expect(right.every((s) => s.isWindow), isTrue);
    });
  });

  group('sleep', () {
    test('best sleep seat is a mid-bus window seat on the shaded side', () {
      // 80% of sun on the left, so the right side is shadier.
      final best = advisor
          .advise(
            layout: layout,
            profile: _profile(leftSun: 0.8),
            goal: SeatGoal.sleep,
          )
          .first;
      expect(best.seat.isWindow, isTrue);
      expect(best.seat.side, SeatSide.right);
      expect(best.seat.rowFraction, inInclusiveRange(0.2, 0.7));
    });

    test('rear and front rows score below the middle', () {
      final all = advisor.adviseAll(
        layout: layout,
        profile: _profile(),
        goal: SeatGoal.sleep,
      );
      double scoreOf(String label) =>
          all.firstWhere((a) => a.seat.label == label).score;
      expect(scoreOf('6A'), greaterThan(scoreOf('11A')));
      expect(scoreOf('6A'), greaterThan(scoreOf('1A')));
    });

    test('a winding route lowers everyone sleep score', () {
      final calm = advisor
          .advise(
            layout: layout,
            profile: _profile(curve: 5),
            goal: SeatGoal.sleep,
          )
          .first;
      final curvy = advisor
          .advise(
            layout: layout,
            profile: _profile(curve: 80),
            goal: SeatGoal.sleep,
          )
          .first;
      expect(curvy.score, lessThan(calm.score));
    });

    test('at night the sun side does not decide the seat', () {
      final all = advisor.adviseAll(
        layout: layout,
        profile: _profile(sunStrength: 0, night: 1, leftSun: 0.5),
        goal: SeatGoal.sleep,
      );
      double scoreOf(String label) =>
          all.firstWhere((a) => a.seat.label == label).score;
      // Mirror seats (left window vs right window) tie when there is no sun.
      expect(scoreOf('6A'), closeTo(scoreOf('6D'), 0.001));
    });

    test('every advice carries explained factors and a 0..100 score', () {
      for (final a in advisor.adviseAll(
        layout: layout,
        profile: _profile(),
        goal: SeatGoal.sleep,
      )) {
        expect(a.score, inInclusiveRange(0, 100));
        expect(a.factors, isNotEmpty);
        expect(a.factors.every((f) => f.detail.isNotEmpty), isTrue);
      }
    });
  });

  group('motion', () {
    test('on a winding route the best seat is a front window seat', () {
      final best = advisor
          .advise(
            layout: layout,
            profile: _profile(curve: 90),
            goal: SeatGoal.motion,
          )
          .first;
      expect(best.seat.isWindow, isTrue);
      expect(best.seat.row, lessThanOrEqualTo(2));
    });

    test('the rear is the worst place on a winding route', () {
      final all = advisor.adviseAll(
        layout: layout,
        profile: _profile(curve: 90),
        goal: SeatGoal.motion,
      );
      expect(all.last.seat.rowFraction, greaterThan(0.8));
      expect(all.last.seat.isWindow, isFalse);
    });

    test('a straight short trip compresses the difference between seats', () {
      final all = advisor.adviseAll(
        layout: layout,
        profile: _profile(curve: 2, hours: 0.5),
        goal: SeatGoal.motion,
      );
      expect(all.first.score - all.last.score, lessThan(15));
      expect(all.first.score, greaterThan(80));
    });

    test('motion score drops as the route gets curvier', () {
      double best(double curve) => advisor
          .advise(
            layout: layout,
            profile: _profile(curve: curve),
            goal: SeatGoal.motion,
          )
          .first
          .score;
      expect(best(90), lessThan(best(5)));
    });
  });

  group('personal', () {
    test('window preference never recommends an aisle seat', () {
      final top = advisor.advise(
        layout: layout,
        profile: _profile(),
        goal: SeatGoal.personal,
        preferences: const SeatPreferences(windowSeat: true),
        topN: 10,
      );
      expect(top.every((a) => a.seat.isWindow), isTrue);
    });

    test('less-sunlight preference follows the shadier side', () {
      final leftSunny = advisor
          .advise(
            layout: layout,
            profile: _profile(leftSun: 0.9),
            goal: SeatGoal.personal,
            preferences: const SeatPreferences(lessSunlight: true),
          )
          .first;
      final rightSunny = advisor
          .advise(
            layout: layout,
            profile: _profile(leftSun: 0.1),
            goal: SeatGoal.personal,
            preferences: const SeatPreferences(lessSunlight: true),
          )
          .first;
      expect(leftSunny.seat.side, SeatSide.right);
      expect(rightSunny.seat.side, SeatSide.left);
    });

    test('motion-sickness preference pushes the pick towards the front', () {
      final pick = advisor
          .advise(
            layout: layout,
            profile: _profile(curve: 80),
            goal: SeatGoal.personal,
            preferences: const SeatPreferences(reducedMotionSickness: true),
          )
          .first;
      expect(pick.seat.row, lessThanOrEqualTo(3));
    });

    test('factors list only what the user asked for', () {
      final pick = advisor
          .advise(
            layout: layout,
            profile: _profile(),
            goal: SeatGoal.personal,
            preferences:
                const SeatPreferences(windowSeat: true, lessSunlight: true),
          )
          .first;
      expect(pick.factors.length, 2);
    });

    test('with no saved preferences it still returns a balanced result', () {
      final pick = advisor.advise(
        layout: layout,
        profile: _profile(),
        goal: SeatGoal.personal,
      );
      expect(pick, hasLength(3));
      expect(pick.first.factors.length, 4);
    });

    test('results are deterministic', () {
      final a = advisor.advise(
        layout: layout,
        profile: _profile(),
        goal: SeatGoal.sleep,
      );
      final b = advisor.advise(
        layout: layout,
        profile: _profile(),
        goal: SeatGoal.sleep,
      );
      expect(
        a.map((x) => x.seat.label).toList(),
        b.map((x) => x.seat.label).toList(),
      );
    });
  });

  group('SeatPreferences', () {
    test('round-trips through JSON', () {
      const p =
          SeatPreferences(windowSeat: true, scenicViews: true, layoutId: '2x1');
      expect(SeatPreferences.fromJson(p.toJson()), p);
    });

    test('missing or null JSON yields defaults', () {
      expect(SeatPreferences.fromJson(null), const SeatPreferences());
      expect(SeatPreferences.fromJson(<String, dynamic>{}).hasAny, isFalse);
    });
  });
}
