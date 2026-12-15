import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/grid_mix.dart';
import '../../services/app_services.dart';
import '../../theme/app_theme.dart';
import '../big_number.dart';
import '../sample_badge.dart';
import '../state_views.dart';
import '../status_badge.dart';

Future<void> showGridInsightsDialog(BuildContext context) {
  final grid = context.read<AppServices>().grid;
  return showDialog<void>(
    context: context,
    builder: (_) =>
        GridInsightsDialog(load: grid.loadMix, isSample: grid.isSample),
  );
}

class GridInsightsDialog extends StatefulWidget {
  const GridInsightsDialog({
    super.key,
    required this.load,
    required this.isSample,
  });

  final Future<GridMix> Function() load;
  final bool isSample;

  @override
  State<GridInsightsDialog> createState() => _GridInsightsDialogState();
}

class _GridInsightsDialogState extends State<GridInsightsDialog> {
  late Future<GridMix> _mix = widget.load();

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.all(AppSpace.xl),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpace.xxl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: AppColors.amber.withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.solar_power_rounded,
                color: AppColors.amber,
                size: 28,
              ),
            ),
            const SizedBox(height: AppSpace.l),
            const Text('Power grid insights', style: AppText.title),
            const SizedBox(height: AppSpace.l),
            FutureBuilder<GridMix>(
              future: _mix,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return InlineError(
                    message: "Couldn't load the grid mix.",
                    onRetry: () => setState(() {
                      _mix = widget.load();
                    }),
                  );
                }
                final mix = snapshot.data;
                if (mix == null) {
                  return const InlineLoading(message: 'Checking the grid…');
                }
                return GridMixSummary(mix: mix, isSample: widget.isSample);
              },
            ),
            const SizedBox(height: AppSpace.xl),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Got it'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Renewable share with a bar; shared by the dialog and the Wallet card.
class GridMixSummary extends StatelessWidget {
  const GridMixSummary({super.key, required this.mix, required this.isSample});

  final GridMix mix;
  final bool isSample;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        BigNumber(
          value: '${mix.renewablePercent}%',
          unit: 'renewable',
          color: AppColors.volt,
        ),
        const SizedBox(height: AppSpace.m),
        Semantics(
          label: '${mix.renewablePercent} percent renewable',
          excludeSemantics: true,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: mix.renewablePercent / 100,
              minHeight: 12,
            ),
          ),
        ),
        const SizedBox(height: AppSpace.s),
        Text(
          'Solar ${mix.solarPercent}%, hydro ${mix.hydroPercent}%',
          style: AppText.label,
        ),
        if (mix.isOptimalTimeToCharge) ...[
          const SizedBox(height: AppSpace.m),
          const StatusBadge(
            label: 'Optimal time to charge!',
            color: AppColors.volt,
          ),
        ],
        if (isSample) ...[
          const SizedBox(height: AppSpace.m),
          const SampleBadge(),
        ],
      ],
    );
  }
}
