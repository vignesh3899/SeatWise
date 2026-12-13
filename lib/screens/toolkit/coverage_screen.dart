import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/coverage.dart';
import '../../models/data_source.dart';
import '../../models/route_context.dart';
import '../../providers/feature_providers.dart';
import '../../providers/route_insights_providers.dart';
import '../../utils/formatters.dart';
import '../../widgets/async_body.dart';
import '../../widgets/data_kind_chip.dart';
import '../../widgets/info_banner.dart';

/// Feature 5: estimated mobile coverage along the route from OpenCelliD tower
/// records. It is an estimate of tower density, NOT a signal measurement.
class CoverageScreen extends ConsumerWidget {
  const CoverageScreen({super.key, required this.route});

  final RouteContext route;

  static Color levelColor(CoverageLevel l) => switch (l) {
        CoverageLevel.likelyGood => Colors.green.shade600,
        CoverageLevel.likelyFair => Colors.amber.shade700,
        CoverageLevel.possiblyWeak => Colors.red.shade500,
        CoverageLevel.noRecords => Colors.blueGrey,
        CoverageLevel.noData => Colors.grey,
      };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final configured = ref.watch(coverageRepositoryProvider).isConfigured;

    return Scaffold(
      appBar: AppBar(title: const Text('Network coverage')),
      body: !configured
          ? const _SetupNeeded()
          : AsyncBody<CoverageReport>(
              value: ref.watch(coverageProvider(route)),
              loadingMessage: 'Checking tower records along your route…',
              onRetry: () => ref.invalidate(coverageProvider(route)),
              builder: (report) => _Content(report: report),
            ),
    );
  }
}

class _SetupNeeded extends StatelessWidget {
  const _SetupNeeded();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: const [
        InfoBanner(
          icon: Icons.key_outlined,
          message:
              'Coverage estimates need a free OpenCelliD API key. Create one at '
              'opencellid.org, add OPENCELLID_API_KEY=<your key> to your .env file '
              'and restart the app. See guide.txt, step "OpenCelliD key". Until then '
              'SeatWise shows no coverage information rather than guessing.',
        ),
      ],
    );
  }
}

class _Content extends ConsumerWidget {
  const _Content({required this.report});

  final CoverageReport report;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final samples = report.samples;
    final total = samples.isEmpty ? 0.0 : samples.last.distanceAlongRouteMeters;
    final estimator = ref.watch(coverageRepositoryProvider).estimator;
    final stretches = estimator.weakStretches(samples, total);
    final unmapped = estimator.unmappedStretches(samples, total);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        DataKindChip(
          kind: DataKind.mapData,
          sourceLabel: 'OpenCelliD',
          updated: report.generatedAt,
        ),
        const SizedBox(height: 8),
        const InfoBanner(
          message:
              'This estimates how many cell towers are on record near each point of '
              'your route. It is not a measured signal and not an operator coverage '
              'map. OpenCelliD is crowd-sourced and incomplete in rural areas, so '
              '"possibly weak" can mean poorly mapped. Download maps and messages '
              'before long rural stretches.',
        ),
        if (!report.hasAnyData || report.failedLookups > 0) ...[
          const SizedBox(height: 8),
          InfoBanner(
            warning: true,
            icon: Icons.cloud_off_outlined,
            message: report.hasAnyData
                ? '${report.failedLookups} of ${samples.length} lookups failed '
                    '(rate limit or network). Those points show "No data".'
                : 'No coverage data could be loaded.',
          ),
        ],
        const SizedBox(height: 16),
        Text('Along your route', style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: SizedBox(
            height: 18,
            child: Row(
              children: [
                for (final s in samples)
                  Expanded(
                    child: ColoredBox(color: CoverageScreen.levelColor(s.level)),
                  ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Start', style: theme.textTheme.bodySmall),
              Text(Formatters.distanceKm(total), style: theme.textTheme.bodySmall),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 12,
          children: [
            for (final l in CoverageLevel.values)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.circle,
                    size: 12,
                    color: CoverageScreen.levelColor(l),
                  ),
                  const SizedBox(width: 4),
                  Text(l.label, style: theme.textTheme.bodySmall),
                ],
              ),
          ],
        ),
        const SizedBox(height: 16),
        Text('Possibly weak areas', style: theme.textTheme.titleMedium),
        const SizedBox(height: 4),
        if (stretches.isEmpty)
          Text(
            report.hasAnyData
                ? 'No stretch with few tower records was found.'
                : 'Unknown (no data).',
            style: theme.textTheme.bodyMedium,
          )
        else
          for (final s in stretches)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                Icons.signal_cellular_connected_no_internet_0_bar,
                color: CoverageScreen.levelColor(CoverageLevel.possiblyWeak),
              ),
              title: Text('Km ${s.startKm.round()} to ${s.endKm.round()}'),
              subtitle: const Text('Only 1-2 tower records on file; signal may drop.'),
            ),
        const SizedBox(height: 16),
        Text('Unmapped areas (unknown)', style: theme.textTheme.titleMedium),
        const SizedBox(height: 4),
        if (unmapped.isEmpty)
          Text(
            'Every sampled point has at least some tower records.',
            style: theme.textTheme.bodyMedium,
          )
        else ...[
          Text(
            'The database lists NO towers here. That can mean poor coverage or '
            'simply that nobody has mapped it. SeatWise cannot tell which.',
            style: theme.textTheme.bodySmall,
          ),
          for (final s in unmapped)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                Icons.help_outline,
                color: CoverageScreen.levelColor(CoverageLevel.noRecords),
              ),
              title: Text('Km ${s.startKm.round()} to ${s.endKm.round()}'),
              subtitle: const Text('No tower records: unknown, not "no signal".'),
            ),
        ],
        const Divider(height: 32),
        Text('Sample points', style: theme.textTheme.titleMedium),
        for (final s in samples)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              Icons.circle,
              size: 14,
              color: CoverageScreen.levelColor(s.level),
            ),
            title: Text(
              'Km ${(s.distanceAlongRouteMeters / 1000).round()} · ${s.level.label}',
            ),
            subtitle: Text(
              s.towerCount == null
                  ? 'Lookup failed'
                  : '${s.towerCount} tower record${s.towerCount == 1 ? '' : 's'} '
                      'within about 10 km',
            ),
          ),
      ],
    );
  }
}
