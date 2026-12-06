import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/data_source.dart';
import '../../models/route_context.dart';
import '../../models/seat_advice.dart';
import '../../providers/live_journey_controller.dart';
import '../../widgets/data_kind_chip.dart';
import 'bus_stops_screen.dart';
import 'coverage_screen.dart';
import 'emergency_stops_screen.dart';
import 'live_journey_screen.dart';
import 'safety_alerts_screen.dart';
import 'seat_guide_screen.dart';

/// Hub for the Phase 2 features of one route.
class JourneyToolkitScreen extends ConsumerWidget {
  const JourneyToolkitScreen({super.key, required this.route});

  final RouteContext route;

  void _open(BuildContext context, Widget screen) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final live = ref.watch(liveJourneyControllerProvider);
    final trackingThis = live.isActive && live.route == route;

    final tiles = <_Tile>[
      _Tile(
        icon: Icons.local_hospital_outlined,
        title: 'Emergency stops',
        subtitle: 'Hospitals, police and 24/7 places near your route',
        kind: DataKind.mapData,
        onTap: () => _open(context, EmergencyStopsScreen(route: route)),
      ),
      _Tile(
        icon: Icons.nights_stay_outlined,
        title: 'Night & road alerts',
        subtitle: 'Closures, roadworks and traveller reports',
        kind: DataKind.communityReport,
        onTap: () => _open(context, SafetyAlertsScreen(route: route)),
      ),
      _Tile(
        icon: Icons.directions_bus_outlined,
        title: 'Bus stop crowds',
        subtitle: 'Crowd levels reported by travellers',
        kind: DataKind.communityReport,
        onTap: () => _open(context, BusStopsScreen(route: route)),
      ),
      _Tile(
        icon: Icons.bedtime_outlined,
        title: 'Best seat for sleeping',
        subtitle: 'Sleep-comfort score with reasons',
        kind: DataKind.estimate,
        onTap: () => _open(
          context,
          SeatGuideScreen(route: route, initialGoal: SeatGoal.sleep),
        ),
      ),
      _Tile(
        icon: Icons.sick_outlined,
        title: 'Motion-sickness seat',
        subtitle: 'Where to sit on a winding route',
        kind: DataKind.estimate,
        onTap: () => _open(
          context,
          SeatGuideScreen(route: route, initialGoal: SeatGoal.motion),
        ),
      ),
      _Tile(
        icon: Icons.person_pin_outlined,
        title: 'Seat for me',
        subtitle: 'Uses your saved preferences',
        kind: DataKind.estimate,
        onTap: () => _open(
          context,
          SeatGuideScreen(route: route, initialGoal: SeatGoal.personal),
        ),
      ),
      _Tile(
        icon: Icons.signal_cellular_alt,
        title: 'Network coverage',
        subtitle: 'Where signal may be weak',
        kind: DataKind.mapData,
        onTap: () => _open(context, CoverageScreen(route: route)),
      ),
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('Journey toolkit')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(route.title, style: theme.textTheme.titleLarge),
          const SizedBox(height: 4),
          Text(
            'Every result is labelled live, community report, map data or estimate.',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 16),
          Card(
            color: theme.colorScheme.primaryContainer,
            child: ListTile(
              leading: Icon(
                trackingThis ? Icons.gps_fixed : Icons.navigation_outlined,
                color: theme.colorScheme.onPrimaryContainer,
              ),
              title: Text(
                trackingThis
                    ? 'Live journey in progress'
                    : 'Start live journey',
                style: TextStyle(color: theme.colorScheme.onPrimaryContainer),
              ),
              subtitle: Text(
                'GPS progress, ETA, arrival alert and sharing',
                style: TextStyle(color: theme.colorScheme.onPrimaryContainer),
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _open(context, LiveJourneyScreen(route: route)),
            ),
          ),
          const SizedBox(height: 8),
          for (final t in tiles)
            Card(
              child: ListTile(
                leading: Icon(t.icon),
                title: Text(t.title),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(t.subtitle),
                    const SizedBox(height: 6),
                    DataKindChip(kind: t.kind),
                  ],
                ),
                isThreeLine: true,
                trailing: const Icon(Icons.chevron_right),
                onTap: t.onTap,
              ),
            ),
        ],
      ),
    );
  }
}

class _Tile {
  const _Tile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.kind,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final DataKind kind;
  final VoidCallback onTap;
}
