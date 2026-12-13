import 'package:equatable/equatable.dart';

import '../core/constants.dart';

/// One seat in a [BusLayout]. "Left" and "right" are relative to the direction
/// of travel, matching the rest of SeatWise.
class Seat extends Equatable {
  const Seat({
    required this.row,
    required this.label,
    required this.side,
    required this.isWindow,
    required this.rowFraction,
    required this.columnFromLeft,
  });

  /// 1-based row number from the front.
  final int row;

  /// e.g. `5A`.
  final String label;
  final SeatSide side;
  final bool isWindow;

  /// 0 = front row, 1 = rear row.
  final double rowFraction;

  /// 0-based column across the bus, counted from the left window.
  final int columnFromLeft;

  String get position =>
      '${side.label.toLowerCase()} ${isWindow ? 'window' : 'aisle'}';

  String get description => 'Seat $label ($position, row $row)';

  @override
  List<Object?> get props => [row, label, side, isWindow];
}

/// A generic seat grid. SeatWise has no access to a specific operator's seat
/// map, so the user picks the closest template. The UI says so.
class BusLayout extends Equatable {
  const BusLayout._({
    required this.id,
    required this.name,
    required this.rows,
    required this.leftColumns,
    required this.rightColumns,
    required this.seats,
  });

  factory BusLayout.build({
    required String id,
    required String name,
    required int rows,
    required int leftColumns,
    required int rightColumns,
    bool rearBench = false,
  }) {
    final seats = <Seat>[];
    final perRow = leftColumns + rightColumns;
    for (var r = 1; r <= rows; r++) {
      final fraction = rows == 1 ? 0.0 : (r - 1) / (rows - 1);
      // Many buses end with one unbroken bench seat (no aisle) of one extra seat.
      final bench = rearBench && r == rows;
      final inRow = bench ? perRow + 1 : perRow;
      for (var c = 0; c < inRow; c++) {
        final SeatSide side;
        final bool isWindow;
        if (bench) {
          final mid = inRow ~/ 2;
          side = inRow.isOdd && c == mid
              ? SeatSide.either
              : (c < mid ? SeatSide.left : SeatSide.right);
          isWindow = c == 0 || c == inRow - 1;
        } else {
          final isLeft = c < leftColumns;
          side = isLeft ? SeatSide.left : SeatSide.right;
          isWindow = isLeft ? c == 0 : c == perRow - 1;
        }
        seats.add(
          Seat(
            row: r,
            label: '$r${String.fromCharCode(65 + c)}',
            side: side,
            isWindow: isWindow,
            rowFraction: fraction,
            columnFromLeft: c,
          ),
        );
      }
    }
    return BusLayout._(
      id: id,
      name: name,
      rows: rows,
      leftColumns: leftColumns,
      rightColumns: rightColumns,
      seats: List<Seat>.unmodifiable(seats),
    );
  }

  /// A layout matching a specific operator's bus. Values are clamped to sane
  /// ranges. The id encodes the shape so it can be saved in the preferences.
  factory BusLayout.custom({
    required int rows,
    required int leftColumns,
    required int rightColumns,
    bool rearBench = false,
  }) {
    final r = rows.clamp(3, 20);
    final l = leftColumns.clamp(1, 3);
    final rt = rightColumns.clamp(0, 3);
    final bench = rearBench && l + rt >= 2;
    return BusLayout.build(
      id: 'c-$r-$l-$rt-${bench ? 1 : 0}',
      name: 'My bus: $l+$rt, $r rows${bench ? ', back bench' : ''}',
      rows: r,
      leftColumns: l,
      rightColumns: rt,
      rearBench: bench,
    );
  }

  final String id;
  final String name;
  final int rows;
  final int leftColumns;
  final int rightColumns;
  final List<Seat> seats;

  int get columns => leftColumns + rightColumns;

  static final BusLayout standard2x2 = BusLayout.build(
    id: '2x2',
    name: 'Standard 2+2 seater',
    rows: 11,
    leftColumns: 2,
    rightColumns: 2,
  );

  static final BusLayout standard2x2Bench = BusLayout.build(
    id: '2x2b',
    name: '2+2 with 5-seat back row',
    rows: 11,
    leftColumns: 2,
    rightColumns: 2,
    rearBench: true,
  );

  static final BusLayout luxury2x1 = BusLayout.build(
    id: '2x1',
    name: 'Luxury / semi-sleeper 2+1',
    rows: 12,
    leftColumns: 2,
    rightColumns: 1,
  );

  static final List<BusLayout> all = [standard2x2, standard2x2Bench, luxury2x1];

  /// Finds a preset by id, or rebuilds a custom layout from its `c-R-L-R-B`
  /// id. Unknown ids fall back to the standard 2+2 layout.
  static BusLayout byId(String? id) {
    if (id != null && id.startsWith('c-')) {
      final p = id.split('-');
      if (p.length == 5) {
        final rows = int.tryParse(p[1]);
        final left = int.tryParse(p[2]);
        final right = int.tryParse(p[3]);
        if (rows != null && left != null && right != null) {
          return BusLayout.custom(
            rows: rows,
            leftColumns: left,
            rightColumns: right,
            rearBench: p[4] == '1',
          );
        }
      }
    }
    return all.firstWhere((l) => l.id == id, orElse: () => standard2x2);
  }

  @override
  List<Object?> get props => [id, rows, leftColumns, rightColumns];
}
