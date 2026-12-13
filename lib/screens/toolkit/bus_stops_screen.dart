import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants.dart';
import '../../models/bus_stop.dart';
import '../../models/data_source.dart';
import '../../models/route_context.dart';
import '../../providers/feature_providers.dart';
import '../../providers/report_actions.dart';
import '../../providers/route_insights_providers.dart';
import '../../repositories/crowd_repository.dart';
import '../../utils/formatters.dart';
import '../../widgets/async_body.dart';
import '../../widgets/data_kind_chip.dart';
import '../../widgets/info_banner.dart';

/// Feature 3: bus stops on the route with crowd levels from recent traveller
/// reports. A stop with no recent report shows "No recent reports" (never a
/// guess).
class BusStopsScreen extends ConsumerStatefulWidget {
  const BusStopsScreen({super.key, required this.route});

  final RouteContext route;

  @override
  ConsumerState<BusStopsScreen> createState() => _BusStopsScreenState();
}

Color _levelColor(CrowdLevel l) => switch (l) {
      CrowdLevel.low => Colors.green.shade600,
      CrowdLevel.medium => Colors.orange.shade700,
      CrowdLevel.high => Colors.red.shade600,
    };

class _BusStopsScreenState extends ConsumerState<BusStopsScreen> {
  String _query = '';
  bool _onlyReported = false;

  @override
  Widget build(BuildContext context) {
    final stops = ref.watch(busStopsProvider(widget.route));

    return Scaffold(
      appBar: AppBar(title: const Text('Bus stop crowds')),
      body: AsyncBody<StopsReport>(
        value: stops,
        loadingMessage: 'Finding bus stops on your route…',
        onRetry: () => ref.invalidate(busStopsProvider(widget.route)),
        isEmpty: (r) => r.stops.isEmpty,
        emptyTitle: 'No bus stops mapped',
        emptyMessage:
            'OpenStreetMap has no bus stops within 150 m of this route. '
            'Inter-city routes often have few mapped stops.',
        emptyIcon: Icons.directions_bus_outlined,
        builder: (report) {
          final q = _query.trim().toLowerCase();
          final shown = report.stops.where((s) {
            if (q.isNotEmpty && !s.name.toLowerCase().contains(q)) return false;
            if (_onlyReported && !report.estimateFor(s.id).hasData) {
              return false;
            }
            return true;
          }).toList();
          final reported = report.stops
              .where((s) => report.estimateFor(s.id).hasData)
              .length;

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    DataKindChip(
                      kind: DataKind.communityReport,
                      sourceLabel: 'Crowd levels',
                      updated: report.fetchedAt,
                    ),
                    const SizedBox(height: 8),
                    const InfoBanner(
                      message:
                          'Crowd levels come only from reports by at least 2 different '
                          'travellers in the last 90 minutes. Stops with fewer show '
                          '"No recent reports" or a count: SeatWise does not guess. Bus locations are not '
                          'live; there is no free live occupancy data.',
                    ),
                    if (report.reportsFailure != null) ...[
                      const SizedBox(height: 8),
                      InfoBanner(
                        warning: true,
                        icon: Icons.cloud_off_outlined,
                        message:
                            'Crowd reports could not be loaded: ${report.reportsFailure!.message}',
                      ),
                    ],
                    const SizedBox(height: 12),
                    TextField(
                      decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.search),
                        hintText: 'Search stops',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      onChanged: (v) => setState(() => _query = v),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text('Only stops with reports ($reported)'),
                      value: _onlyReported,
                      onChanged: (v) => setState(() => _onlyReported = v),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: shown.isEmpty
                    ? const EmptyView(
                        title: 'No stops match',
                        message: 'Try clearing the search or the filter.',
                        icon: Icons.search_off,
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                        itemCount: shown.length,
                        itemBuilder: (context, i) => _StopTile(
                          stop: shown[i],
                          estimate: report.estimateFor(shown[i].id),
                          onTap: () => _openReportSheet(shown[i]),
                        ),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _openReportSheet(BusStop stop) {
    return showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => _CrowdReportSheet(
        stop: stop,
        onShowOnMap: () => ref
            .read(launcherServiceProvider)
            .openDirections(stop.location, stop.name),
        onSubmit: (level) async {
          final error = await ref.read(reportActionsProvider).submitCrowd(
                stop: stop,
                level: level,
              );
          if (!mounted) return;
          Navigator.of(sheetContext).pop();
          if (error == null) ref.invalidate(busStopsProvider(widget.route));
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(error ?? 'Thanks, your report was shared.')),
          );
        },
      ),
    );
  }
}

class _StopTile extends StatelessWidget {
  const _StopTile({
    required this.stop,
    required this.estimate,
    required this.onTap,
  });

  final BusStop stop;
  final StopCrowdEstimate estimate;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final level = estimate.level;
    final color =
        level == null ? theme.colorScheme.outline : _levelColor(level);
    final distance = Formatters.distanceKm(stop.distanceAlongRouteMeters);

    final String subtitle;
    if (estimate.needsMoreReports) {
      subtitle = '$distance from the start · ${estimate.reportCount} report so '
          'far, ${AppConstants.crowdMinIndependentReports} needed to show a level';
    } else if (level == null) {
      subtitle = '$distance from the start · No recent reports';
    } else {
      final n = estimate.reportCount;
      subtitle = '$distance from the start · $n report${n == 1 ? '' : 's'}, '
          'updated ${Formatters.ago(estimate.lastUpdated!)}';
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        onTap: onTap,
        leading: CircleAvatar(
          backgroundColor: color.withValues(alpha: 0.15),
          child: Icon(Icons.directions_bus_outlined, color: color),
        ),
        title: Text(stop.name),
        subtitle: Text(subtitle),
        trailing: level == null
            ? const Icon(Icons.add_comment_outlined)
            : Chip(
                label: Text(level.label),
                side: BorderSide(color: color),
                visualDensity: VisualDensity.compact,
              ),
      ),
    );
  }
}

class _CrowdReportSheet extends StatefulWidget {
  const _CrowdReportSheet({
    required this.stop,
    required this.onSubmit,
    required this.onShowOnMap,
  });

  final BusStop stop;
  final Future<void> Function(CrowdLevel level) onSubmit;
  final VoidCallback onShowOnMap;

  @override
  State<_CrowdReportSheet> createState() => _CrowdReportSheetState();
}

class _CrowdReportSheetState extends State<_CrowdReportSheet> {
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'How crowded is ${widget.stop.name}?',
            style: theme.textTheme.titleLarge,
          ),
          const SizedBox(height: 4),
          Text(
            'You must be within 300 m of the stop. Your newest report replaces your '
            'earlier one for this stop.',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 4),
          Text(
            'Stop location: ${widget.stop.location.lat.toStringAsFixed(5)}, '
            '${widget.stop.location.lng.toStringAsFixed(5)}',
            style: theme.textTheme.bodySmall,
          ),
          TextButton.icon(
            onPressed: widget.onShowOnMap,
            icon: const Icon(Icons.map_outlined),
            label: const Text('Show on map'),
          ),
          const SizedBox(height: 8),
          if (_busy)
            const Center(child: CircularProgressIndicator())
          else
            Row(
              children: [
                for (final level in CrowdLevel.values)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: FilledButton.tonal(
                        onPressed: () async {
                          setState(() => _busy = true);
                          await widget.onSubmit(level);
                        },
                        child: Text(level.label),
                      ),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
