import 'package:equatable/equatable.dart';

import 'seat_layout.dart';

/// What the seat advice is optimised for.
enum SeatGoal {
  sleep('Sleep'),
  motion('Motion comfort'),
  personal('For me');

  const SeatGoal(this.label);
  final String label;
}

/// One reason behind a seat's score. [score] is 0..1 where higher is better
/// for the traveller; the UI colours it good / neutral / poor.
class SeatFactor extends Equatable {
  const SeatFactor({
    required this.label,
    required this.score,
    required this.detail,
  });

  final String label;
  final double score;
  final String detail;

  bool get isGood => score >= 0.66;
  bool get isPoor => score < 0.4;

  @override
  List<Object?> get props => [label, score, detail];
}

/// A scored seat with the factors that explain the score.
class SeatAdvice extends Equatable {
  const SeatAdvice({
    required this.seat,
    required this.goal,
    required this.score,
    required this.factors,
  });

  final Seat seat;
  final SeatGoal goal;

  /// 0..100.
  final double score;
  final List<SeatFactor> factors;

  int get roundedScore => score.round();

  @override
  List<Object?> get props => [seat, goal, score, factors];
}
