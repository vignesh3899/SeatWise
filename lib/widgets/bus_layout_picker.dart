import 'package:flutter/material.dart';

import '../models/seat_layout.dart';

/// Chooses the bus seat map: a preset, or "My own bus" described by rows,
/// columns and an optional 5-seat back row, so advice matches the operator's
/// real coach as closely as the traveller can describe it.
class BusLayoutPicker extends StatelessWidget {
  const BusLayoutPicker({
    super.key,
    required this.selectedId,
    required this.onChanged,
  });

  final String selectedId;
  final ValueChanged<String> onChanged;

  bool get _isCustom => selectedId.startsWith('c-');

  Future<void> _openCustomDialog(BuildContext context) async {
    final start = BusLayout.byId(_isCustom ? selectedId : 'c-11-2-2-0');
    final chosen = await showDialog<BusLayout>(
      context: context,
      builder: (_) => _CustomLayoutDialog(initial: start),
    );
    if (chosen != null) onChanged(chosen.id);
  }

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      children: [
        for (final l in BusLayout.all)
          ChoiceChip(
            label: Text(l.name),
            selected: l.id == selectedId,
            onSelected: (_) => onChanged(l.id),
          ),
        ChoiceChip(
          avatar: const Icon(Icons.edit_outlined, size: 18),
          label: Text(_isCustom ? BusLayout.byId(selectedId).name : 'My own bus…'),
          selected: _isCustom,
          onSelected: (_) => _openCustomDialog(context),
        ),
      ],
    );
  }
}

class _CustomLayoutDialog extends StatefulWidget {
  const _CustomLayoutDialog({required this.initial});

  final BusLayout initial;

  @override
  State<_CustomLayoutDialog> createState() => _CustomLayoutDialogState();
}

class _CustomLayoutDialogState extends State<_CustomLayoutDialog> {
  late int _rows = widget.initial.rows;
  late int _left = widget.initial.leftColumns;
  late int _right = widget.initial.rightColumns;
  late bool _bench = widget.initial.seats.length >
      widget.initial.rows * widget.initial.columns;

  BusLayout get _layout => BusLayout.custom(
        rows: _rows,
        leftColumns: _left,
        rightColumns: _right,
        rearBench: _bench,
      );

  Widget _stepper(String label, int value, int min, int max, ValueChanged<int> set) {
    return Row(
      children: [
        Expanded(child: Text(label)),
        IconButton(
          tooltip: 'Fewer $label',
          icon: const Icon(Icons.remove_circle_outline),
          onPressed: value > min ? () => setState(() => set(value - 1)) : null,
        ),
        SizedBox(width: 28, child: Text('$value', textAlign: TextAlign.center)),
        IconButton(
          tooltip: 'More $label',
          icon: const Icon(Icons.add_circle_outline),
          onPressed: value < max ? () => setState(() => set(value + 1)) : null,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final layout = _layout;
    return AlertDialog(
      title: const Text('Describe your bus'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _stepper('Rows', _rows, 3, 20, (v) => _rows = v),
          _stepper('Seats left of aisle', _left, 1, 3, (v) => _left = v),
          _stepper('Seats right of aisle', _right, 0, 3, (v) => _right = v),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('5-seat back row (no aisle)'),
            value: _bench,
            onChanged: (v) => setState(() => _bench = v),
          ),
          const SizedBox(height: 4),
          Text(
            '${layout.seats.length} seats. Left and right are as seen facing '
            'forward.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(layout),
          child: const Text('Use this layout'),
        ),
      ],
    );
  }
}
