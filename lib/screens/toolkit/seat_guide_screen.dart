import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/data_source.dart';
import '../../models/route_context.dart';
import '../../models/route_profile.dart';
import '../../models/seat_advice.dart';
import '../../models/seat_layout.dart';
import '../../models/seat_preferences.dart';
import '../../providers/feature_providers.dart';
import '../../providers/route_insights_providers.dart';
import '../../providers/seat_preferences_controller.dart';
import '../../utils/formatters.dart';
import '../../widgets/async_body.dart';
import '../../widgets/data_kind_chip.dart';
import '../../widgets/info_banner.dart';
import '../../widgets/seat_layout_diagram.dart';
import 'seat_preferences_screen.dart';

/// Features 4, 6 and 7: best seat for sleeping, personalised seat and the
/// motion-sickness-friendly seat, as three views of the same seat advisor.
class SeatGuideScreen extends ConsumerStatefulWidget {
  const SeatGuideScreen({
    super.key,
    required this.route,
    this.initialGoal = SeatGoal.sleep,
  });

  final RouteContext route;
  final SeatGoal initialGoal;

  @override
  ConsumerState<SeatGuideScreen> createState() => _SeatGuideScreenState();
}

class _SeatGuideScreenState extends ConsumerState<SeatGuideScreen> {
  late SeatGoal _goal = widget.initialGoal;
  String? _layoutId;
  String? _selectedLabel;

  void _openPreferences() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const SeatPreferencesScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(routeProfileProvider(widget.route));
    final prefs = ref.watch(seatPreferencesControllerProvider).valueOrNull ??
        const SeatPreferences();
    final layout = BusLayout.byId(_layoutId ?? prefs.layoutId);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Seat guide'),
        actions: [
          IconButton(
            tooltip: 'Seat preferences',
            icon: const Icon(Icons.tune),
            onPressed: _openPreferences,
          ),
        ],
      ),
      body: AsyncBody<RouteProfile>(
        value: profile,
        loadingMessage: 'Analysing your route…',
        onRetry: () => ref.invalidate(routeProfileProvider(widget.route)),
        builder: (p) => _buildContent(context, p, prefs, layout),
      ),
    );
  }

  Widget _buildContent(
    BuildContext context,
    RouteProfile profile,
    SeatPreferences prefs,
    BusLayout layout,
  ) {
    final theme = Theme.of(context);
    final advisor = ref.watch(seatAdvisorProvider);
    final all = advisor.adviseAll(
      layout: layout,
      profile: profile,
      goal: _goal,
      preferences: prefs,
      recommendation: widget.route.recommendation,
    );
    final top = all.take(3).toList();
    final byLabel = {for (final a in all) a.seat.label: a};
    final focus = byLabel[_selectedLabel] ?? top.first;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        SegmentedButton<SeatGoal>(
          segments: [
            for (final g in SeatGoal.values)
              ButtonSegment(value: g, label: Text(g.label)),
          ],
          selected: {_goal},
          onSelectionChanged: (v) => setState(() {
            _goal = v.first;
            _selectedLabel = null;
          }),
        ),
        const SizedBox(height: 12),
        if (_goal == SeatGoal.personal && !prefs.hasAny)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: InfoBanner(
              icon: Icons.tune,
              message:
                  'You have not saved any preferences yet, so this is a balanced '
                  'default. Save yours for a personalised pick.',
              action: FilledButton.tonal(
                onPressed: _openPreferences,
                child: const Text('Set preferences'),
              ),
            ),
          ),
        _RouteFacts(profile: profile),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          children: [
            for (final l in BusLayout.all)
              ChoiceChip(
                label: Text(l.name),
                selected: l.id == layout.id,
                onSelected: (_) => setState(() {
                  _layoutId = l.id;
                  _selectedLabel = null;
                }),
              ),
          ],
        ),
        const SizedBox(height: 12),
        _AdviceCard(
          advice: focus,
          isTopPick: focus.seat.label == top.first.seat.label,
          scoreName: switch (_goal) {
            SeatGoal.sleep => 'Sleep-comfort score',
            SeatGoal.motion => 'Motion-comfort score',
            SeatGoal.personal => 'Match for you',
          },
        ),
        const SizedBox(height: 16),
        Text('Top picks', style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            for (final a in top)
              ActionChip(
                avatar: const Icon(Icons.event_seat, size: 18),
                label: Text('${a.seat.label} · ${a.roundedScore}'),
                onPressed: () => setState(() => _selectedLabel = a.seat.label),
              ),
          ],
        ),
        const SizedBox(height: 16),
        Text('Whole bus', style: theme.textTheme.titleMedium),
        Text(
          'Greener is better for this goal. Tap a seat to see why.',
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 8),
        SeatLayoutDiagram(
          layout: layout,
          scores: {for (final a in all) a.seat.label: a.score},
          picks: {for (final a in top) a.seat.label},
          selected: focus.seat.label,
          onSeatTap: (seat) => setState(() => _selectedLabel = seat.label),
        ),
        const SizedBox(height: 16),
        const DataKindChip(kind: DataKind.estimate, sourceLabel: 'SeatWise'),
        const SizedBox(height: 8),
        const InfoBanner(
          message:
              'Scores are rule-of-thumb estimates, not measurements. The seat map is a '
              'generic template: your operator\'s real layout, suspension and road '
              'surface are unknown, and road-surface data is not used. Left and right '
              'are relative to the direction of travel.',
        ),
      ],
    );
  }
}

class _RouteFacts extends StatelessWidget {
  const _RouteFacts({required this.profile});

  final RouteProfile profile;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sunText = profile.sunStrength < 0.05
        ? 'Mostly after dark'
        : 'Sun: ${(profile.leftSunShare * 100).round()}% left · '
            '${(profile.rightSunShare * 100).round()}% right';
    final bends = profile.sharpCurveCount;

    final facts = <(IconData, String)>[
      (
        Icons.schedule,
        '${Formatters.duration(profile.duration)} · '
            '${profile.distanceKm.toStringAsFixed(0)} km',
      ),
      (
        Icons.turn_slight_right,
        '${profile.curviness.label} · $bends sharp bend${bends == 1 ? '' : 's'}',
      ),
      (Icons.wb_sunny_outlined, sunText),
      if (profile.hasNightPortion)
        (
          Icons.nights_stay_outlined,
          '${(profile.nightFraction * 100).round()}% after dark',
        ),
    ];

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('About this route', style: theme.textTheme.titleSmall),
            const SizedBox(height: 6),
            for (final f in facts)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  children: [
                    Icon(f.$1, size: 18, color: theme.colorScheme.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(f.$2, style: theme.textTheme.bodyMedium),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _AdviceCard extends StatelessWidget {
  const _AdviceCard({
    required this.advice,
    required this.isTopPick,
    required this.scoreName,
  });

  final SeatAdvice advice;
  final bool isTopPick;
  final String scoreName;

  static Color _factorColor(BuildContext context, SeatFactor f) {
    if (f.isGood) return Colors.green.shade600;
    if (f.isPoor) return Colors.red.shade600;
    return Theme.of(context).colorScheme.outline;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scoreColor = SeatLayoutDiagram.heat(advice.score);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                SizedBox(
                  width: 72,
                  height: 72,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      SizedBox.expand(
                        child: CircularProgressIndicator(
                          value: advice.score / 100,
                          strokeWidth: 7,
                          color: scoreColor,
                          backgroundColor: scoreColor.withValues(alpha: 0.2),
                        ),
                      ),
                      Text(
                        '${advice.roundedScore}',
                        style: theme.textTheme.titleLarge
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isTopPick
                            ? 'Best seat: ${advice.seat.label}'
                            : 'Seat ${advice.seat.label}',
                        style: theme.textTheme.titleLarge,
                      ),
                      Text(
                        '${advice.seat.description}\n'
                        '$scoreName: ${advice.roundedScore}/100',
                        style: theme.textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const Divider(height: 24),
            Text('Why', style: theme.textTheme.titleSmall),
            const SizedBox(height: 4),
            for (final f in advice.factors)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      f.isGood
                          ? Icons.check_circle_outline
                          : f.isPoor
                              ? Icons.remove_circle_outline
                              : Icons.info_outline,
                      size: 20,
                      color: _factorColor(context, f),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(f.label, style: theme.textTheme.labelLarge),
                          Text(f.detail, style: theme.textTheme.bodySmall),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
