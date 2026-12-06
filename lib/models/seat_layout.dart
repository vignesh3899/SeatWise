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
  }) {
    final seats = <Seat>[];
    final perRow = leftColumns + rightColumns;
    for (var r = 1; r <= rows; r++) {
      final fraction = rows == 1 ? 0.0 : (r - 1) / (rows - 1);
      for (var c = 0; c < perRow; c++) {
        final isLeft = c < leftColumns;
        final isWindow = isLeft ? c == 0 : c == perRow - 1;
        seats.add(
          Seat(
            row: r,
            label: '$r${String.fromCharCode(65 + c)}',
            side: isLeft ? SeatSide.left : SeatSide.right,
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

  static final BusLayout luxury2x1 = BusLayout.build(
    id: '2x1',
    name: 'Luxury / semi-sleeper 2+1',
    rows: 12,
    leftColumns: 2,
    rightColumns: 1,
  );

  static final List<BusLayout> all = [standard2x2, luxury2x1];

  static BusLayout byId(String? id) =>
      all.firstWhere((l) => l.id == id, orElse: () => standard2x2);

  @override
  List<Object?> get props => [id, rows, leftColumns, rightColumns];
}
