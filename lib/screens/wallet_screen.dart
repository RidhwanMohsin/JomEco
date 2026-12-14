import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/connector_info.dart';
import '../models/grid_mix.dart';
import '../services/app_services.dart';
import '../state/wallet_controller.dart';
import '../theme/app_theme.dart';
import '../utils/money.dart';
import '../widgets/app_card.dart';
import '../widgets/big_number.dart';
import '../widgets/dialogs/grid_insights_dialog.dart';
import '../widgets/dialogs/start_charging_dialog.dart';
import '../widgets/sample_badge.dart';
import '../widgets/section_header.dart';
import '../widgets/state_views.dart';
import '../widgets/status_badge.dart';
import '../widgets/top_up_sheet.dart';

class WalletScreen extends StatefulWidget {
  const WalletScreen({super.key});

  @override
  State<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends State<WalletScreen> {
  late final AppServices _services = context.read<AppServices>();
  late Future<GridMix> _grid = _services.grid.loadMix();
  late Future<List<ConnectorInfo>> _connectors = _services.charging
      .loadConnectors();

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.page,
          AppSpace.xl,
          AppSpace.page,
          AppSpace.xxxl,
        ),
        children: [
          const Text('JomCharge Wallet', style: AppText.title),
          const SizedBox(height: AppSpace.xl),
          const _BalanceCard(),
          const SizedBox(height: AppSpace.xxxl),
          const SectionHeader('Live Grid Insights'),
          AppCard(
            child: FutureBuilder<GridMix>(
              future: _grid,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return InlineError(
                    message: "Couldn't load the grid mix.",
                    onRetry: () =>
                        setState(() => _grid = _services.grid.loadMix()),
                  );
                }
                final mix = snapshot.data;
                if (mix == null) {
                  return const InlineLoading(message: 'Checking the grid…');
                }
                return GridMixSummary(
                  mix: mix,
                  isSample: _services.grid.isSample,
                );
              },
            ),
          ),
          const SizedBox(height: AppSpace.xxxl),
          SectionHeader(
            'Available Connectors',
            trailing: _services.charging.isSample ? const SampleBadge() : null,
          ),
          FutureBuilder<List<ConnectorInfo>>(
            future: _connectors,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return InlineError(
                  message: "Couldn't load connectors.",
                  onRetry: () => setState(
                    () => _connectors = _services.charging.loadConnectors(),
                  ),
                );
              }
              final connectors = snapshot.data;
              if (connectors == null) {
                return const InlineLoading(message: 'Loading connectors…');
              }
              if (connectors.isEmpty) {
                return const Text(
                  'No connectors are listed for this charger.',
                  style: AppText.label,
                );
              }
              return Column(
                children: [
                  for (final connector in connectors) ...[
                    _ConnectorTile(connector: connector),
                    const SizedBox(height: AppSpace.m),
                  ],
                  const Text(
                    'Tap an available connector to start charging.',
                    style: AppText.caption,
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _BalanceCard extends StatelessWidget {
  const _BalanceCard();

  @override
  Widget build(BuildContext context) {
    final wallet = context.watch<WalletController>();
    final balance = wallet.balanceSen;

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF07100C),
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.volt.withValues(alpha: 0.35)),
        boxShadow: [
          BoxShadow(
            color: AppColors.volt.withValues(alpha: 0.10),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      padding: const EdgeInsets.all(AppSpace.xxl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(child: Text('Balance', style: AppText.label)),
              Icon(
                Icons.contactless_outlined,
                color: AppColors.volt.withValues(alpha: 0.9),
                size: 30,
                semanticLabel: 'Contactless',
              ),
            ],
          ),
          const SizedBox(height: AppSpace.s),
          if (wallet.hasError)
            InlineError(
              message: "Couldn't load your balance.",
              onRetry: wallet.load,
            )
          else if (balance == null)
            const InlineLoading(message: 'Loading balance…')
          else
            KeyedSubtree(
              key: const Key('wallet-balance'),
              child: BigNumber(value: formatRm(balance), color: AppColors.volt),
            ),
          if (wallet.isSample) ...[
            const SizedBox(height: AppSpace.s),
            const SampleBadge(label: 'Sample balance'),
          ],
          const SizedBox(height: AppSpace.xl),
          Wrap(
            spacing: AppSpace.s,
            runSpacing: AppSpace.s,
            children: [
              FilledButton.icon(
                onPressed: balance == null
                    ? null
                    : () => showTopUpSheet(context),
                icon: const Icon(Icons.add_rounded),
                label: const Text('Top up'),
              ),
              OutlinedButton.icon(
                onPressed: () => showGridInsightsDialog(context),
                icon: const Icon(Icons.solar_power_rounded),
                label: const Text('Grid info'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ConnectorTile extends StatelessWidget {
  const _ConnectorTile({required this.connector});

  final ConnectorInfo connector;

  @override
  Widget build(BuildContext context) {
    final available = connector.isAvailable;
    return Semantics(
      button: available,
      label:
          '${connector.name}, ${connector.currentType} ${connector.powerKw} kilowatts, '
          '${available ? 'available. Start charging' : 'busy'}',
      excludeSemantics: true,
      child: AppCard(
        padding: const EdgeInsets.all(AppSpace.l),
        onTap: available ? () => startChargingFlow(context) : null,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: AppColors.surfaceRaised,
                borderRadius: BorderRadius.circular(AppRadius.chip + 4),
              ),
              child: Icon(
                connector.currentType == 'DC'
                    ? Icons.electric_bolt_rounded
                    : Icons.power_rounded,
                color: available ? AppColors.volt : AppColors.textMuted,
              ),
            ),
            const SizedBox(width: AppSpace.m),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(connector.name, style: AppText.heading),
                  Text(
                    '${connector.currentType}, ${connector.powerKw} kW',
                    style: AppText.label,
                  ),
                  const SizedBox(height: AppSpace.s),
                  StatusBadge(
                    label: available ? 'Available' : 'Busy',
                    color: available ? AppColors.volt : AppColors.danger,
                  ),
                ],
              ),
            ),
            if (available)
              const Padding(
                padding: EdgeInsets.only(top: AppSpace.m),
                child: Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.textMuted,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
