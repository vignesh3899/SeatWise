import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/data_source.dart';
import '../../models/route_alert.dart';
import '../../models/route_context.dart';
import '../../models/route_profile.dart';
import '../../providers/report_actions.dart';
import '../../providers/route_insights_providers.dart';
import '../../repositories/safety_repository.dart';
import '../../utils/formatters.dart';
import '../../widgets/async_body.dart';
import '../../widgets/data_kind_chip.dart';
import '../../widgets/info_banner.dart';

/// Feature 2: closures, roadworks and reported incidents along the route, with
/// a night-travel summary. There is no live incident feed: map data (not
/// real-time) and community reports are shown, each clearly labelled.
class SafetyAlertsScreen extends ConsumerWidget {
  const SafetyAlertsScreen({super.key, required this.route});

  final RouteContext route;

  static Color severityColor(BuildContext context, AlertSeverity s) {
    return switch (s) {
      AlertSeverity.high => Colors.red.shade600,
      AlertSeverity.medium => Colors.orange.shade700,
      AlertSeverity.low => Theme.of(context).colorScheme.outline,
    };
  }

  static IconData icon(AlertType t) => switch (t) {
        AlertType.closure => Icons.block,
        AlertType.construction => Icons.construction,
        AlertType.accident => Icons.car_crash_outlined,
        AlertType.hazard => Icons.warning_amber_outlined,
        AlertType.flooding => Icons.flood_outlined,
        AlertType.poorRoad => Icons.edit_road_outlined,
        AlertType.poorLighting => Icons.lightbulb_outline,
        AlertType.breakdown => Icons.build_outlined,
        AlertType.other => Icons.report_outlined,
      };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final alerts = ref.watch(routeAlertsProvider(route));
    final profile = ref.watch(routeProfileProvider(route));

    return Scaffold(
      appBar: AppBar(title: const Text('Night & road alerts')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openReportSheet(context),
        icon: const Icon(Icons.add_alert_outlined),
        label: const Text('Report an issue'),
      ),
      body: AsyncBody<AlertsReport>(
        value: alerts,
        loadingMessage: 'Checking your route…',
        onRetry: () => ref.invalidate(routeAlertsProvider(route)),
        builder: (report) => RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(routeAlertsProvider(route));
            await ref
                .read(routeAlertsProvider(route).future)
                .catchError((_) => report);
          },
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
            children: [
              _NightBanner(profile: profile),
              const SizedBox(height: 8),
              const InfoBanner(
                message:
                    'SeatWise has no live traffic or police incident feed. Alerts below '
                    'come from OpenStreetMap (not real-time, may be outdated) and from '
                    'reports by other travellers (unverified). An empty list does not '
                    'mean the road is clear.',
              ),
              if (report.mapDataFailure != null) ...[
                const SizedBox(height: 8),
                InfoBanner(
                  warning: true,
                  icon: Icons.cloud_off_outlined,
                  message:
                      'Map data could not be loaded: ${report.mapDataFailure!.message}',
                ),
              ],
              if (report.communityFailure != null) ...[
                const SizedBox(height: 8),
                InfoBanner(
                  warning: true,
                  icon: Icons.cloud_off_outlined,
                  message:
                      'Community reports could not be loaded: ${report.communityFailure!.message}',
                ),
              ],
              const SizedBox(height: 12),
              Text(
                '${report.alerts.length} alert${report.alerts.length == 1 ? '' : 's'} '
                'along your route',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              if (report.alerts.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 32),
                  child: EmptyView(
                    title: 'No reported issues',
                    message:
                        'No closures, roadworks or recent traveller reports were found.',
                    icon: Icons.check_circle_outline,
                  ),
                )
              else
                for (final a in report.alerts) _AlertCard(alert: a),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openReportSheet(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _ReportSheet(route: route),
    );
  }
}

class _NightBanner extends StatelessWidget {
  const _NightBanner({required this.profile});

  final AsyncValue<RouteProfile> profile;

  @override
  Widget build(BuildContext context) {
    return profile.when(
      loading: () => const LinearProgressIndicator(),
      error: (_, __) => const SizedBox.shrink(),
      data: (p) {
        final dark = p.hasNightPortion;
        final from = p.firstDarkAt != null
            ? ' (from about ${Formatters.time(p.firstDarkAt!)})'
            : '';
        final text = dark
            ? '${(p.nightFraction * 100).round()}% of this journey is after dark$from. '
                'Keep your phone charged, share your progress with someone you trust '
                'and note the emergency stops on your route.'
            : 'This journey is in daylight.';
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const DataKindChip(
              kind: DataKind.estimate,
              sourceLabel: 'Sun position',
            ),
            const SizedBox(height: 8),
            InfoBanner(
              icon: dark ? Icons.nights_stay_outlined : Icons.wb_sunny_outlined,
              message: text,
            ),
          ],
        );
      },
    );
  }
}

class _AlertCard extends ConsumerWidget {
  const _AlertCard({required this.alert});

  final RouteAlert alert;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final color = SafetyAlertsScreen.severityColor(context, alert.severity);

    final String when;
    if (alert.reportedAt == null) {
      when = 'Map edit date unknown';
    } else if (alert.isCommunityReport) {
      when = 'Reported ${Formatters.ago(alert.reportedAt!)}';
    } else {
      when = 'Map last edited ${Formatters.dateTime(alert.reportedAt!)}';
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(SafetyAlertsScreen.icon(alert.type), color: color),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(alert.title, style: theme.textTheme.titleMedium),
                ),
                Chip(
                  label: Text('${alert.severity.label} severity'),
                  visualDensity: VisualDensity.compact,
                  side: BorderSide(color: color),
                ),
              ],
            ),
            if (alert.description.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(alert.description, style: theme.textTheme.bodyMedium),
            ],
            const SizedBox(height: 6),
            Text(
              '${Formatters.distanceKm(alert.distanceAlongRouteMeters)} from the start · '
              '${Formatters.distanceKm(alert.distanceFromRouteMeters)} off the route · $when',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 6),
            DataKindChip(
              kind: alert.source.kind,
              sourceLabel: alert.source.label,
              updated: alert.isCommunityReport ? alert.reportedAt : null,
            ),
            if (alert.isCommunityReport)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: () async {
                    final messenger = ScaffoldMessenger.of(context);
                    final error =
                        await ref.read(reportActionsProvider).flagAlert(alert);
                    messenger.showSnackBar(
                      SnackBar(
                        content: Text(
                          error ??
                              'Thanks. Reports flagged by several people are hidden.',
                        ),
                      ),
                    );
                  },
                  icon: const Icon(Icons.flag_outlined, size: 18),
                  label: const Text('Report as wrong'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ReportSheet extends ConsumerStatefulWidget {
  const _ReportSheet({required this.route});

  final RouteContext route;

  @override
  ConsumerState<_ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends ConsumerState<_ReportSheet> {
  AlertType _type = AlertType.hazard;
  AlertSeverity _severity = AlertSeverity.medium;
  final _note = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _busy = true);
    final error = await ref.read(reportActionsProvider).submitAlert(
          route: widget.route,
          type: _type,
          severity: _severity,
          note: _note.text,
        );
    if (!mounted) return;
    setState(() => _busy = false);

    final messenger = ScaffoldMessenger.of(context);
    if (error == null) {
      ref.invalidate(routeAlertsProvider(widget.route));
      Navigator.of(context).pop();
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Thanks, your report was shared with other travellers.'),
        ),
      );
    } else {
      messenger.showSnackBar(SnackBar(content: Text(error)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Report an issue', style: theme.textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(
              'Reports use your current position, so you must be near your route. '
              'They are visible to other SeatWise users for a few hours.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: [
                for (final t in AlertType.reportable)
                  ChoiceChip(
                    label: Text(t.label),
                    avatar: Icon(SafetyAlertsScreen.icon(t), size: 18),
                    selected: _type == t,
                    onSelected: (_) => setState(() => _type = t),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            SegmentedButton<AlertSeverity>(
              segments: [
                for (final s in AlertSeverity.values)
                  ButtonSegment(value: s, label: Text(s.label)),
              ],
              selected: {_severity},
              onSelectionChanged: (v) => setState(() => _severity = v.first),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _note,
              maxLength: 140,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Details (optional)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _busy ? null : _submit,
                icon: _busy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.send_outlined),
                label: Text(_busy ? 'Submitting…' : 'Submit report'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
