import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/station.dart';
import '../services/location_service.dart';
import '../state/favourites_controller.dart';
import '../state/location_controller.dart';
import '../theme/app_theme.dart';
import '../theme/status_colors.dart';
import 'app_card.dart';
import 'state_views.dart';
import 'station_sheet.dart';

/// Home's list of saved stations. Tapping one opens its details, with
/// directions one tap away.
class SavedStationsCard extends StatelessWidget {
  const SavedStationsCard({super.key, required this.onOpenMap});

  /// Shows the map, where stations are saved.
  final VoidCallback onOpenMap;

  /// Home shows this many; the map's Saved filter shows them all.
  static const int shown = 3;

  @override
  Widget build(BuildContext context) {
    final favourites = context.watch<FavouritesController>();
    final location = context.watch<LocationController>();
    final stations = favourites.stations;

    if (stations == null) {
      return AppCard(
        child: favourites.hasError
            ? InlineError(
                message: "Couldn't load your saved stations.",
                onRetry: favourites.load,
              )
            : const InlineLoading(message: 'Loading saved stations…'),
      );
    }

    if (stations.isEmpty) {
      return AppCard(
        padding: const EdgeInsets.all(AppSpace.l),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.favorite_border_rounded, color: AppColors.textMuted),
                SizedBox(width: AppSpace.m),
                Expanded(
                  child: Text(
                    'Tap the heart on a station to keep it here, one tap from '
                    'directions.',
                    style: AppText.body,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpace.m),
            OutlinedButton.icon(
              onPressed: onOpenMap,
              icon: const Icon(Icons.map_rounded),
              label: const Text('Find stations'),
            ),
          ],
        ),
      );
    }

    final sorted = location.nearestFirst(stations);
    return AppCard(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.s),
      child: Column(
        children: [
          for (final station in sorted.take(shown))
            _SavedRow(
              station: station,
              distanceKm: location.distanceTo(station),
            ),
          if (stations.length > shown)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.l,
                AppSpace.xs,
                AppSpace.l,
                AppSpace.s,
              ),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  '${stations.length - shown} more under Saved on the map.',
                  style: AppText.caption,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _SavedRow extends StatelessWidget {
  const _SavedRow({required this.station, required this.distanceKm});

  final Station station;
  final double? distanceKm;

  @override
  Widget build(BuildContext context) {
    final statusColor = colorForStatus(station.status);
    final details = [
      station.status,
      if (distanceKm != null) formatDistance(distanceKm!),
      if (station.bestPowerKw != null) formatKw(station.bestPowerKw!),
    ].join(', ');

    return InkWell(
      onTap: () => showStationSheet(context, station),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: kLargeTapTarget),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpace.l,
            vertical: AppSpace.m,
          ),
          child: Row(
            children: [
              Icon(Icons.ev_station_rounded, color: statusColor),
              const SizedBox(width: AppSpace.m),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(station.name, style: AppText.bodyStrong),
                    const SizedBox(height: 2),
                    Text(details, style: AppText.label),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: AppColors.textMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
