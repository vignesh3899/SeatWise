import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/seat_layout.dart';
import '../../models/seat_preferences.dart';
import '../../providers/seat_preferences_controller.dart';
import '../../widgets/async_body.dart';

/// Feature 6: saved seating preferences used by the personalised seat pick.
class SeatPreferencesScreen extends ConsumerWidget {
  const SeatPreferencesScreen({super.key});

  Future<void> _save(
    BuildContext context,
    WidgetRef ref,
    SeatPreferences next,
  ) async {
    final result =
        await ref.read(seatPreferencesControllerProvider.notifier).save(next);
    if (!context.mounted) return;
    result.when(
      onSuccess: (_) {},
      onFailure: (failure) => ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(failure.message))),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(seatPreferencesControllerProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Seat preferences')),
      body: AsyncBody<SeatPreferences>(
        value: state,
        onRetry: () => ref.invalidate(seatPreferencesControllerProvider),
        builder: (p) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              'Saved to your account. SeatWise combines these with your route\'s sun, '
              'curves and scenery to pick your seat.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              secondary: const Icon(Icons.window_outlined),
              title: const Text('Window seat'),
              value: p.windowSeat,
              onChanged: (v) => _save(context, ref, p.copyWith(windowSeat: v)),
            ),
            SwitchListTile(
              secondary: const Icon(Icons.beach_access_outlined),
              title: const Text('Less sunlight'),
              value: p.lessSunlight,
              onChanged: (v) =>
                  _save(context, ref, p.copyWith(lessSunlight: v)),
            ),
            SwitchListTile(
              secondary: const Icon(Icons.landscape_outlined),
              title: const Text('Scenic views'),
              value: p.scenicViews,
              onChanged: (v) => _save(context, ref, p.copyWith(scenicViews: v)),
            ),
            SwitchListTile(
              secondary: const Icon(Icons.bedtime_outlined),
              title: const Text('Sleeping comfort'),
              value: p.sleepingComfort,
              onChanged: (v) =>
                  _save(context, ref, p.copyWith(sleepingComfort: v)),
            ),
            SwitchListTile(
              secondary: const Icon(Icons.sick_outlined),
              title: const Text('Reduced motion sickness'),
              value: p.reducedMotionSickness,
              onChanged: (v) =>
                  _save(context, ref, p.copyWith(reducedMotionSickness: v)),
            ),
            const Divider(height: 32),
            Text(
              'Usual bus type',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                for (final l in BusLayout.all)
                  ChoiceChip(
                    label: Text(l.name),
                    selected: l.id == p.layoutId,
                    onSelected: (_) =>
                        _save(context, ref, p.copyWith(layoutId: l.id)),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'The seat map is a generic template; pick the closest match.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}
