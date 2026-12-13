import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/live_journey.dart';
import '../../models/route_context.dart';
import '../../providers/feature_providers.dart';
import '../../providers/live_journey_controller.dart';
import '../../providers/route_insights_providers.dart';
import '../../providers/trusted_contacts_controller.dart';
import '../../utils/formatters.dart';
import '../../widgets/async_body.dart';
import '../../widgets/info_banner.dart';
import '../../widgets/route_map.dart';
import 'trusted_contacts_screen.dart';

/// Feature 8: GPS journey tracking with route progress, ETA, arrival
/// notifications and a manual progress message to trusted contacts.
class LiveJourneyScreen extends ConsumerWidget {
  const LiveJourneyScreen({
    super.key,
    required this.route,
    this.autoStart = false,
  });

  final RouteContext route;

  /// Start tracking as soon as the route is ready (used by "Resume").
  final bool autoStart;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final resolved = ref.watch(resolvedRouteProvider(route));

    return Scaffold(
      appBar: AppBar(title: const Text('Live journey')),
      body: AsyncBody<RouteContext>(
        value: resolved,
        loadingMessage: 'Loading your route…',
        onRetry: () => ref.invalidate(resolvedRouteProvider(route)),
        builder: (r) => _Body(route: r, autoStart: autoStart),
      ),
    );
  }
}

class _Body extends ConsumerStatefulWidget {
  const _Body({required this.route, required this.autoStart});

  final RouteContext route;
  final bool autoStart;

  @override
  ConsumerState<_Body> createState() => _BodyState();
}

class _BodyState extends ConsumerState<_Body> {
  @override
  void initState() {
    super.initState();
    if (widget.autoStart) {
      Future.microtask(() {
        if (!mounted) return;
        final live = ref.read(liveJourneyControllerProvider);
        if (!live.isActive) {
          ref.read(liveJourneyControllerProvider.notifier).start(widget.route);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final route = widget.route;
    final live = ref.watch(liveJourneyControllerProvider);
    final controller = ref.read(liveJourneyControllerProvider.notifier);
    final state = live.route == route ? live : const LiveJourneyState();
    final active =
        state.status == LiveStatus.tracking || state.status == LiveStatus.arrived;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        SizedBox(
          height: 260,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: RouteMap(
              polyline: route.polyline,
              markers: [
                RouteMap.pin(
                  route.origin,
                  Icons.trip_origin,
                  Colors.green.shade600,
                  size: 22,
                ),
                RouteMap.pin(route.destination, Icons.flag, Colors.red.shade600),
                if (state.progress != null)
                  RouteMap.pin(
                    state.progress!.position,
                    Icons.directions_bus,
                    Theme.of(context).colorScheme.primary,
                    size: 34,
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        switch (state.status) {
          LiveStatus.idle => _Intro(onStart: () => controller.start(route)),
          LiveStatus.starting => const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: CircularProgressIndicator(),
              ),
            ),
          LiveStatus.needsPermission ||
          LiveStatus.permissionBlocked ||
          LiveStatus.locationOff ||
          LiveStatus.error =>
            _Problem(
              state: state,
              onRetry: () => controller.start(route),
              onOpenSettings: () {
                final location = ref.read(locationServiceProvider);
                if (state.status == LiveStatus.locationOff) {
                  location.openLocationSettings();
                } else {
                  location.openAppSettings();
                }
              },
            ),
          LiveStatus.tracking || LiveStatus.arrived => _Progress(state: state),
        },
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          secondary: const Icon(Icons.battery_saver_outlined),
          title: const Text('Battery saver'),
          subtitle: const Text(
            'Less frequent, coarser GPS. Progress updates a little slower but '
            'uses less battery on long trips.',
          ),
          value: live.batterySaver,
          onChanged: controller.setBatterySaver,
        ),
        if (active) ...[
          const SizedBox(height: 16),
          const _ShareActions(),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: controller.stop,
            icon: const Icon(Icons.stop_circle_outlined),
            label: Text(
              state.status == LiveStatus.arrived ? 'Finish' : 'Stop tracking',
            ),
          ),
        ],
      ],
    );
  }
}

class _Intro extends StatelessWidget {
  const _Intro({required this.onStart});

  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const InfoBanner(
          icon: Icons.lock_outline,
          message:
              'SeatWise uses your phone\'s GPS while you travel to show progress and '
              'an estimated arrival, and can alert you as you near your stop. Your '
              'position stays on this phone and is never uploaded. You decide if and '
              'when to send an update to someone.',
        ),
        const SizedBox(height: 8),
        const InfoBanner(
          icon: Icons.notifications_active_outlined,
          message:
              'Android will show a "journey in progress" notification while tracking '
              'is on, and may ask for location and notification permission.',
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: onStart,
          icon: const Icon(Icons.play_arrow),
          label: const Text('Start tracking'),
        ),
      ],
    );
  }
}

class _Problem extends StatelessWidget {
  const _Problem({
    required this.state,
    required this.onRetry,
    required this.onOpenSettings,
  });

  final LiveJourneyState state;
  final VoidCallback onRetry;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final needsSettings = state.status == LiveStatus.permissionBlocked ||
        state.status == LiveStatus.locationOff;
    return Column(
      children: [
        InfoBanner(
          warning: true,
          icon: Icons.location_off_outlined,
          message: state.message ?? 'Tracking could not start.',
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: FilledButton(
                onPressed: onRetry,
                child: const Text('Try again'),
              ),
            ),
            if (needsSettings) ...[
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  onPressed: onOpenSettings,
                  child: const Text('Open settings'),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

class _Progress extends StatelessWidget {
  const _Progress({required this.state});

  final LiveJourneyState state;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = state.progress;

    if (p == null) {
      return const InfoBanner(
        icon: Icons.gps_not_fixed,
        message:
            'Waiting for a GPS fix. Move near a window or go outside if this takes long.',
      );
    }

    final speed = p.speedMetersPerSecond;
    final speedKmh = speed == null ? null : speed * 3.6;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (p.hasArrived)
          const InfoBanner(
            icon: Icons.check_circle_outline,
            message: 'You have arrived. Tracking has stopped.',
          ),
        if (state.gpsLost) ...[
          const InfoBanner(
            warning: true,
            icon: Icons.gps_off,
            message:
                'GPS signal lost. Progress and ETA are out of date until it returns.',
          ),
          const SizedBox(height: 8),
        ],
        if (p.isOffRoute) ...[
          InfoBanner(
            warning: true,
            icon: Icons.alt_route,
            message:
                'You appear to be ${Formatters.distanceKm(p.offRouteMeters)} from the '
                'planned route. Progress is measured to the nearest point on it.',
          ),
          const SizedBox(height: 8),
        ],
        if (!state.notificationsAllowed) ...[
          const InfoBanner(
            icon: Icons.notifications_off_outlined,
            message:
                'Notifications are off, so you will not get an arrival alert. You can '
                'enable them in system settings.',
          ),
          const SizedBox(height: 8),
        ],
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${(p.fractionComplete * 100).round()}% of the way',
                        style: theme.textTheme.titleLarge,
                      ),
                    ),
                    Text('${Formatters.distanceKm(p.remainingMeters)} to go'),
                  ],
                ),
                const SizedBox(height: 8),
                LinearProgressIndicator(value: p.fractionComplete, minHeight: 8),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: _Stat(
                        label: p.hasArrived ? 'Arrived' : 'Estimated arrival',
                        value: Formatters.time(p.estimatedArrival),
                        caption: p.hasArrived
                            ? null
                            : '${Formatters.duration(p.remainingDuration)} left · '
                                'estimate, not traffic-aware\n'
                                'Based on: ${p.etaBasis.label}',
                      ),
                    ),
                    Expanded(
                      child: _Stat(
                        label: 'Speed',
                        value:
                            speedKmh == null ? '--' : '${speedKmh.round()} km/h',
                        caption: 'Live from GPS',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Last GPS update ${Formatters.ago(p.fixTime)}',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value, this.caption});

  final String label;
  final String value;
  final String? caption;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: theme.textTheme.labelMedium),
        Text(value, style: theme.textTheme.headlineSmall),
        if (caption != null) Text(caption!, style: theme.textTheme.bodySmall),
      ],
    );
  }
}

class _ShareActions extends ConsumerWidget {
  const _ShareActions();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final contacts = ref.watch(trustedContactsControllerProvider);
    final controller = ref.read(liveJourneyControllerProvider.notifier);
    final messenger = ScaffoldMessenger.of(context);

    Future<void> share(List<TrustedContact> targets) async {
      final ok = await controller.shareProgress(targets);
      if (!ok) {
        messenger.showSnackBar(
          const SnackBar(
            content: Text('No SMS app could be opened on this phone.'),
          ),
        );
      }
    }

    final count = contacts.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton.icon(
          onPressed: contacts.isEmpty ? null : () => share(contacts),
          icon: const Icon(Icons.sms_outlined),
          label: Text(
            contacts.isEmpty
                ? 'Send progress (add a contact first)'
                : 'Send progress to $count contact${count == 1 ? '' : 's'}',
          ),
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            TextButton.icon(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const TrustedContactsScreen(),
                ),
              ),
              icon: const Icon(Icons.group_outlined),
              label: const Text('Trusted contacts'),
            ),
            TextButton.icon(
              onPressed: () async {
                await Clipboard.setData(
                  ClipboardData(text: controller.shareText()),
                );
                messenger.showSnackBar(
                  const SnackBar(content: Text('Journey update copied.')),
                );
              },
              icon: const Icon(Icons.copy_outlined),
              label: const Text('Copy update'),
            ),
          ],
        ),
        Text(
          'Sends a one-time snapshot with a map link. It is not live tracking.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }
}
