import 'package:flutter/material.dart';

import '../engine/confidence_explainer.dart';
import '../models/data_source.dart';
import '../models/seat_recommendation.dart';
import '../models/weather_point.dart';
import '../utils/formatters.dart';
import 'data_kind_chip.dart';

/// "How sure are we, and where did this come from?" for a recommendation.
/// Shows an overall reliability level, the reason behind each factor, and the
/// source and freshness of every input, so a confident-looking answer never
/// hides thin data.
class ReliabilityCard extends StatelessWidget {
  const ReliabilityCard({
    super.key,
    required this.recommendation,
    this.calculatedAt,
  });

  final SeatRecommendation recommendation;

  /// When the recommendation was calculated; null means "just now".
  final DateTime? calculatedAt;

  static Color _color(BuildContext context, Reliability r) => switch (r) {
        Reliability.high => Colors.green.shade600,
        Reliability.medium => Colors.orange.shade700,
        Reliability.low => Theme.of(context).colorScheme.error,
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final confidence = const ConfidenceExplainer().explain(recommendation);
    final when = calculatedAt == null ? 'just now' : Formatters.ago(calculatedAt!);
    final weather = recommendation.weatherSamples;
    final forecast = weather.isNotEmpty &&
        weather.every((w) => w.source == WeatherSource.forecast);

    return Card(
      child: Theme(
        data: theme.copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          leading: Icon(
            Icons.verified_outlined,
            color: _color(context, confidence.overall),
          ),
          title: Text('Reliability: ${confidence.overall.label}'),
          subtitle: Text('How sure we are, and where the data came from · $when'),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final f in confidence.factors)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.circle, size: 10, color: _color(context, f.level)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${f.label}: ${f.level.label}',
                            style: theme.textTheme.labelLarge,
                          ),
                          Text(f.detail, style: theme.textTheme.bodySmall),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            const Divider(height: 24),
            Text('Sources', style: theme.textTheme.titleSmall),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                const DataKindChip(
                  kind: DataKind.estimate,
                  sourceLabel: 'Sun position (calculated)',
                ),
                const DataKindChip(
                  kind: DataKind.mapData,
                  sourceLabel: 'Route: OpenRouteService, no live traffic',
                ),
                const DataKindChip(
                  kind: DataKind.mapData,
                  sourceLabel: 'Scenery: OpenStreetMap',
                ),
                DataKindChip(
                  kind: forecast ? DataKind.estimate : DataKind.live,
                  sourceLabel: weather.isEmpty
                      ? 'Weather: unavailable'
                      : forecast
                          ? 'Weather: OpenWeather forecast'
                          : 'Weather: OpenWeather current',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
