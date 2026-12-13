import 'package:flutter/material.dart';

import '../models/seat_layout.dart';

/// Top-down view of a generic bus layout, front at the top. Each seat is
/// coloured by its score (red = poor, green = good); the top picks get a ring.
class SeatLayoutDiagram extends StatelessWidget {
  const SeatLayoutDiagram({
    super.key,
    required this.layout,
    required this.scores,
    this.picks = const {},
    this.selected,
    this.onSeatTap,
  });

  final BusLayout layout;

  /// Seat label -> score 0..100.
  final Map<String, double> scores;

  /// Labels of the recommended seats.
  final Set<String> picks;
  final String? selected;
  final ValueChanged<Seat>? onSeatTap;

  static Color heat(double score) {
    final t = (score / 100).clamp(0.0, 1.0);
    final low = Colors.red.shade400;
    final mid = Colors.amber.shade600;
    final high = Colors.green.shade500;
    return t < 0.5
        ? Color.lerp(low, mid, t * 2)!
        : Color.lerp(mid, high, (t - 0.5) * 2)!;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rows = <int, List<Seat>>{};
    for (final seat in layout.seats) {
      rows.putIfAbsent(seat.row, () => []).add(seat);
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        const aisle = 28.0;
        const gap = 4.0;
        // The widest row (a back bench has one extra seat) sets the cell size.
        final widest = rows.values.fold<int>(
          layout.columns,
          (m, r) => r.length > m ? r.length : m,
        );
        final cell = ((constraints.maxWidth - aisle - gap * 2 * widest) / widest)
            .clamp(26.0, 48.0);

        Widget seatCell(Seat seat) {
          final score = scores[seat.label] ?? 0;
          final isPick = picks.contains(seat.label);
          final isSelected = selected == seat.label;
          return Padding(
            padding: const EdgeInsets.all(gap),
            child: Semantics(
              button: onSeatTap != null,
              label:
                  'Seat ${seat.label}, ${seat.position}, score ${score.round()} out of 100',
              child: InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: onSeatTap == null ? null : () => onSeatTap!(seat),
                child: Container(
                  width: cell,
                  height: cell,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: heat(score).withValues(alpha: 0.85),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: isSelected
                          ? theme.colorScheme.primary
                          : isPick
                              ? theme.colorScheme.onSurface
                              : Colors.transparent,
                      width: isSelected || isPick ? 3 : 0,
                    ),
                  ),
                  child: Text(
                    seat.label,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: Colors.black87,
                      fontWeight: isPick ? FontWeight.w800 : FontWeight.w500,
                    ),
                  ),
                ),
              ),
            ),
          );
        }

        return Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 6),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                'FRONT · driver',
                textAlign: TextAlign.center,
                style: theme.textTheme.labelSmall,
              ),
            ),
            const SizedBox(height: 6),
            for (final row in rows.values)
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: row.length > layout.columns
                    // Back bench: one unbroken row with no aisle gap.
                    ? [for (final seat in row) seatCell(seat)]
                    : [
                        for (final seat in row.where(
                          (s) => s.columnFromLeft < layout.leftColumns,
                        ))
                          seatCell(seat),
                        const SizedBox(width: aisle),
                        for (final seat in row.where(
                          (s) => s.columnFromLeft >= layout.leftColumns,
                        ))
                          seatCell(seat),
                      ],
              ),
            const SizedBox(height: 6),
            Text('REAR', style: theme.textTheme.labelSmall),
          ],
        );
      },
    );
  }
}
