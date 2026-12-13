import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/data_source.dart';
import '../../models/emergency_facility.dart';
import '../../repositories/emergency_repository.dart';
import '../../models/route_context.dart';
import '../../providers/feature_providers.dart';
import '../../providers/route_insights_providers.dart';
import '../../utils/formatters.dart';
import '../../widgets/async_body.dart';
import '../../widgets/data_kind_chip.dart';
import '../../widgets/info_banner.dart';

/// Feature 1: hospitals, police stations and 24/7 facilities along the route.
class EmergencyStopsScreen extends ConsumerStatefulWidget {
  const EmergencyStopsScreen({super.key, required this.route});

  final RouteContext route;

  @override
  ConsumerState<EmergencyStopsScreen> createState() =>
      _EmergencyStopsScreenState();
}

class _EmergencyStopsScreenState extends ConsumerState<EmergencyStopsScreen> {
  final Set<FacilityType> _types = {FacilityType.hospital, FacilityType.police};
  bool _only24h = false;

  static IconData _icon(FacilityType t) => switch (t) {
        FacilityType.hospital => Icons.local_hospital_outlined,
        FacilityType.police => Icons.local_police_outlined,
        FacilityType.pharmacy => Icons.medication_outlined,
        FacilityType.clinic => Icons.medical_services_outlined,
        FacilityType.fuel => Icons.local_gas_station_outlined,
        FacilityType.foodAndDrink => Icons.restaurant_outlined,
      };

  @override
  Widget build(BuildContext context) {
    final facilities = ref.watch(emergencyFacilitiesProvider(widget.route));

    return Scaffold(
      appBar: AppBar(title: const Text('Emergency stops')),
      body: AsyncBody<EmergencyReport>(
        value: facilities,
        loadingMessage: 'Searching along your route…',
        onRetry: () => ref.invalidate(emergencyFacilitiesProvider(widget.route)),
        isEmpty: (r) => r.facilities.isEmpty,
        emptyTitle: 'Nothing found near this route',
        emptyMessage:
            'OpenStreetMap has no hospitals or police stations within 3 km of this '
            'route. That can mean the area is poorly mapped, not that none exist.',
        emptyIcon: Icons.local_hospital_outlined,
        builder: (report) {
          final all = report.facilities;
          final shown = all
              .where((f) => _types.contains(f.type))
              .where((f) => !_only24h || f.is24h)
              .toList();

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              DataKindChip(
                kind: DataKind.mapData,
                sourceLabel: 'OpenStreetMap',
                updated: report.fetchedAt,
              ),
              const SizedBox(height: 12),
              InfoBanner(
                icon: Icons.call_outlined,
                message:
                    'In an emergency call 112 (India\'s national emergency number).',
                action: FilledButton.tonalIcon(
                  onPressed: () => ref.read(launcherServiceProvider).call('112'),
                  icon: const Icon(Icons.phone),
                  label: const Text('Dial 112'),
                ),
              ),
              const SizedBox(height: 8),
              const InfoBanner(
                message:
                    'Phone numbers and opening hours come from volunteers and may be '
                    'outdated. Numbers are shown only when they are mapped; SeatWise '
                    'never makes one up.',
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                children: [
                  for (final t in FacilityType.values)
                    FilterChip(
                      label: Text(t.label),
                      avatar: Icon(_icon(t), size: 18),
                      selected: _types.contains(t),
                      onSelected: (on) => setState(() {
                        on ? _types.add(t) : _types.remove(t);
                      }),
                    ),
                  FilterChip(
                    label: const Text('24/7 only'),
                    selected: _only24h,
                    onSelected: (on) => setState(() => _only24h = on),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Showing ${shown.length} of ${all.length} · ordered along your route',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 8),
              if (shown.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 32),
                  child: EmptyView(
                    title: 'No matches for these filters',
                    message: 'Try turning on more facility types.',
                    icon: Icons.filter_alt_off_outlined,
                  ),
                )
              else
                for (final f in shown)
                  _FacilityCard(facility: f, icon: _icon(f.type)),
            ],
          );
        },
      ),
    );
  }
}

class _FacilityCard extends ConsumerWidget {
  const _FacilityCard({required this.facility, required this.icon});

  final EmergencyFacility facility;
  final IconData icon;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final launcher = ref.read(launcherServiceProvider);
    final f = facility;

    final details = <String>[
      '${Formatters.distanceKm(f.distanceAlongRouteMeters)} from the start',
      '${Formatters.distanceKm(f.distanceFromRouteMeters)} off the route',
    ];

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: theme.colorScheme.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(f.name, style: theme.textTheme.titleMedium),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(details.join(' · '), style: theme.textTheme.bodySmall),
            if (f.address != null)
              Text(f.address!, style: theme.textTheme.bodySmall),
            const SizedBox(height: 2),
            Text(
              f.freshnessDate == null
                  ? 'No verification date on OpenStreetMap: please call to confirm.'
                  : '${f.lastCheckedOn != null ? 'Verified' : 'Last edited'} on '
                      '${f.freshnessDate!.toLocal().toString().substring(0, 10)}'
                      '${f.isStale(DateTime.now()) ? ' (over 2 years ago: may be outdated)' : ''}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: f.isStale(DateTime.now())
                    ? theme.colorScheme.error
                    : theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                Chip(
                  label: Text(f.type.label),
                  visualDensity: VisualDensity.compact,
                ),
                if (f.is24h)
                  const Chip(
                    label: Text('Open 24/7'),
                    visualDensity: VisualDensity.compact,
                  )
                else if (f.openingHours != null)
                  Chip(
                    label: Text(f.openingHours!),
                    visualDensity: VisualDensity.compact,
                  ),
                if (f.hasEmergencyDepartment == true)
                  const Chip(
                    label: Text('Emergency dept.'),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 4,
              children: [
                TextButton.icon(
                  onPressed: () async {
                    final ok = await launcher.openDirections(f.location, f.name);
                    if (!ok && context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('No maps app could be opened.'),
                        ),
                      );
                    }
                  },
                  icon: const Icon(Icons.directions_outlined),
                  label: const Text('Directions'),
                ),
                TextButton.icon(
                  onPressed: () => launcher.openUrl(f.osmUrl),
                  icon: const Icon(Icons.edit_location_alt_outlined),
                  label: const Text('Fix on OSM'),
                ),
                if (f.phone != null)
                  TextButton.icon(
                    onPressed: () => launcher.call(f.phone!),
                    icon: const Icon(Icons.phone_outlined),
                    label: Text(f.phone!, overflow: TextOverflow.ellipsis),
                  )
                else
                  Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: Text(
                      'No phone mapped',
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
