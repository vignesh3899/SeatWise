import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/feature_providers.dart';
import '../providers/live_journey_controller.dart';
import '../screens/toolkit/live_journey_screen.dart';

/// Shown across the top of the app while there is no network connection, so
/// failures elsewhere are understood instead of looking like bugs.
class OfflineBanner extends ConsumerWidget {
  const OfflineBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final online = ref.watch(onlineStatusProvider).valueOrNull ?? true;
    if (online) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.errorContainer,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: [
              Icon(
                Icons.cloud_off_outlined,
                size: 18,
                color: scheme.onErrorContainer,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'You are offline. Saved journeys still open; planning a new '
                  'journey and the toolkit need internet.',
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(color: scheme.onErrorContainer),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Offers to resume a live journey that was interrupted (app closed, crashed
/// or killed by the system while tracking).
class ResumeJourneyBanner extends ConsumerWidget {
  const ResumeJourneyBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pending = ref.watch(pendingJourneyProvider);
    if (pending == null) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;

    return Material(
      color: scheme.primaryContainer,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
          child: Row(
            children: [
              Icon(Icons.gps_fixed, size: 20, color: scheme.onPrimaryContainer),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Your journey ${pending.title} was interrupted.',
                  style: Theme.of(context)
                      .textTheme
                      .bodyMedium
                      ?.copyWith(color: scheme.onPrimaryContainer),
                ),
              ),
              TextButton(
                onPressed: () async {
                  await ref
                      .read(liveJourneyControllerProvider.notifier)
                      .discardPending();
                  ref.invalidate(pendingJourneyProvider);
                },
                child: const Text('Dismiss'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) =>
                        LiveJourneyScreen(route: pending, autoStart: true),
                  ),
                ),
                child: const Text('Resume'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
