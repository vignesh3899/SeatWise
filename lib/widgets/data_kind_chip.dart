import 'package:flutter/material.dart';

import '../models/data_source.dart';
import '../utils/formatters.dart';

/// Shows whether information is live, a community report, map data or an
/// estimate (and optionally how old it is). Placed next to every Phase 2
/// result so users never mistake an estimate for a real-time reading.
class DataKindChip extends StatelessWidget {
  const DataKindChip({
    super.key,
    required this.kind,
    this.updated,
    this.sourceLabel,
  });

  final DataKind kind;
  final DateTime? updated;

  /// e.g. "OpenStreetMap". Shown before the kind label when given.
  final String? sourceLabel;

  IconData get _icon => switch (kind) {
        DataKind.live => Icons.sensors,
        DataKind.communityReport => Icons.groups_outlined,
        DataKind.mapData => Icons.map_outlined,
        DataKind.estimate => Icons.calculate_outlined,
      };

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = switch (kind) {
      DataKind.live => scheme.primary,
      DataKind.communityReport => scheme.tertiary,
      DataKind.mapData => scheme.secondary,
      DataKind.estimate => scheme.outline,
    };
    final text = [
      if (sourceLabel != null) sourceLabel!,
      kind.label,
      if (updated != null) 'updated ${Formatters.ago(updated!)}',
    ].join(' · ');

    return Semantics(
      label: 'Data type: $text',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withValues(alpha: 0.4)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(_icon, size: 14, color: color),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                text,
                style: Theme.of(context)
                    .textTheme
                    .labelSmall
                    ?.copyWith(color: color, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
