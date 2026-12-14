import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/air_quality.dart';
import '../models/station.dart';
import '../models/station_insight.dart';
import '../services/app_services.dart';
import '../theme/app_theme.dart';
import '../theme/status_colors.dart';
import 'sample_badge.dart';
import 'status_badge.dart';

const String navigateLabel = 'Navigate via Low-Emission Route';
const String navigatePlaceholderMessage =
    "Low-emission routing isn't available yet. This button is a placeholder.";

/// "9 min" or "2 h 6 min".
String formatDriveTime(int minutes) {
  if (minutes < 60) return '$minutes min';
  final hours = minutes ~/ 60;
  final rest = minutes % 60;
  return rest == 0 ? '$hours h' : '$hours h $rest min';
}

Future<void> showStationSheet(BuildContext context, Station station) {
  final insights = context.read<AppServices>().stationInsights;
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => StationSheet(
      station: station,
      insight: insights.insightFor(station),
      isSample: insights.isSample,
      originLabel: insights.originLabel,
    ),
  );
}

class StationSheet extends StatelessWidget {
  const StationSheet({
    super.key,
    required this.station,
    required this.insight,
    required this.isSample,
    required this.originLabel,
  });

  final Station station;
  final StationInsight insight;
  final bool isSample;
  final String originLabel;

  @override
  Widget build(BuildContext context) {
    final category = AqiCategory.fromIndex(insight.airQualityIndex);
    final metrics = [
      _Metric(
        icon: Icons.route_rounded,
        label: 'Distance',
        value: '${insight.distanceKm.toStringAsFixed(1)} km',
        detail: '${formatDriveTime(insight.driveMinutes)} drive',
      ),
      _Metric(
        icon: Icons.bolt_rounded,
        label: 'Power',
        value: '${insight.powerKw} kW',
        detail: 'Maximum output',
      ),
      _Metric(
        icon: Icons.ev_station_rounded,
        label: 'Plugs available',
        value: '${insight.plugsAvailable} of ${insight.plugsTotal}',
        detail: insight.plugsAvailable == 0 ? 'All in use' : 'Free now',
        valueColor: insight.plugsAvailable == 0 ? AppColors.danger : null,
      ),
      _Metric(
        icon: Icons.air_rounded,
        label: 'Air quality',
        value: '${insight.airQualityIndex} AQI',
        detail: category.label,
        valueColor: colorForAqi(category),
      ),
    ];

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.85,
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.page,
          0,
          AppSpace.page,
          AppSpace.xxl,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(station.name, style: AppText.title),
            const SizedBox(height: AppSpace.m),
            Wrap(
              spacing: AppSpace.s,
              runSpacing: AppSpace.s,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                StatusBadge(
                  label: station.status,
                  color: colorForStatus(station.status),
                ),
                if (isSample) const SampleBadge(label: 'Sample details'),
              ],
            ),
            const SizedBox(height: AppSpace.xl),
            LayoutBuilder(
              builder: (context, constraints) {
                final textScale = MediaQuery.textScalerOf(context).scale(1);
                final columns = constraints.maxWidth < 320 || textScale > 1.3
                    ? 1
                    : 2;
                final tileWidth =
                    (constraints.maxWidth - AppSpace.m * (columns - 1)) /
                    columns;
                return Wrap(
                  spacing: AppSpace.m,
                  runSpacing: AppSpace.m,
                  children: [
                    for (final metric in metrics)
                      SizedBox(width: tileWidth, child: metric),
                  ],
                );
              },
            ),
            const SizedBox(height: AppSpace.m),
            Text(
              'Distance and drive time are measured from $originLabel. '
              'Power, plugs and air quality are sample values.',
              style: AppText.caption,
            ),
            const SizedBox(height: AppSpace.xl),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () {
                  final messenger = ScaffoldMessenger.of(context);
                  Navigator.of(context).pop();
                  messenger
                    ..hideCurrentSnackBar()
                    ..showSnackBar(
                      const SnackBar(content: Text(navigatePlaceholderMessage)),
                    );
                },
                icon: const Icon(Icons.eco_rounded),
                label: const Text(navigateLabel, textAlign: TextAlign.center),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpace.l,
                    vertical: AppSpace.m,
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpace.s),
            const Center(
              child: Text(
                'Placeholder: routing is not available yet',
                style: AppText.caption,
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({
    required this.icon,
    required this.label,
    required this.value,
    required this.detail,
    this.valueColor,
  });

  final IconData icon;
  final String label;
  final String value;
  final String detail;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpace.l),
      decoration: BoxDecoration(
        color: AppColors.surfaceRaised,
        borderRadius: BorderRadius.circular(AppRadius.control),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: AppColors.textMuted),
              const SizedBox(width: AppSpace.s),
              Expanded(child: Text(label, style: AppText.caption)),
            ],
          ),
          const SizedBox(height: AppSpace.s),
          Text(value, style: AppText.heading.copyWith(color: valueColor)),
          Text(detail, style: AppText.caption),
        ],
      ),
    );
  }
}
