import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/connector_info.dart';
import '../models/grid_mix.dart';
import '../models/wallet_transaction.dart';
import '../services/app_services.dart';
import 'account/change_password_screen.dart';
import 'admin_screen.dart';
import 'account/delete_account_screen.dart';
import '../state/auth_controller.dart';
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
  void initState() {
    super.initState();
    // After this frame: loading notifies listeners, which can't happen
    // while the tree is building.
    final wallet = context.read<WalletController>();
    WidgetsBinding.instance.addPostFrameCallback((_) => wallet.loadHistory());
  }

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
          const SectionHeader('Recent activity'),
          const _HistoryCard(),
          const SizedBox(height: AppSpace.xxxl),
          const SectionHeader('Live Grid Insights'),
          AppCard(
            child: FutureBuilder<GridMix>(
              future: _grid,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return InlineError(
                    message: "Couldn't load the grid mix.",
                    onRetry: () => setState(() {
                      _grid = _services.grid.loadMix();
                    }),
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
                  onRetry: () => setState(() {
                    _connectors = _services.charging.loadConnectors();
                  }),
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
          const SizedBox(height: AppSpace.xxxl),
          const SectionHeader('Account'),
          const _AccountCard(),
        ],
      ),
    );
  }
}

/// "15 Dec, 2:05 pm" in the phone's time zone.
String formatWhen(DateTime time) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  final local = time.toLocal();
  final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
  final minute = local.minute.toString().padLeft(2, '0');
  final half = local.hour < 12 ? 'am' : 'pm';
  return '${local.day} ${months[local.month - 1]}, $hour:$minute $half';
}

class _HistoryCard extends StatelessWidget {
  const _HistoryCard();

  static const int _shown = 5;

  @override
  Widget build(BuildContext context) {
    final wallet = context.watch<WalletController>();
    final history = wallet.history;

    final Widget child;
    if (wallet.historyHasError) {
      child = InlineError(
        message: "Couldn't load your activity.",
        onRetry: wallet.loadHistory,
      );
    } else if (history == null) {
      child = const InlineLoading(message: 'Loading activity…');
    } else if (history.isEmpty) {
      child = const Text(
        'No activity yet. Top-ups and charging fees will show here.',
        style: AppText.label,
      );
    } else {
      final shown = history.take(_shown).toList();
      child = Column(
        children: [
          for (var i = 0; i < shown.length; i++) ...[
            if (i > 0) const Divider(height: AppSpace.xl),
            _HistoryRow(entry: shown[i]),
          ],
        ],
      );
    }

    return AppCard(padding: const EdgeInsets.all(AppSpace.l), child: child);
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({required this.entry});

  final WalletTransaction entry;

  @override
  Widget build(BuildContext context) {
    final incoming = entry.amountSen >= 0;
    final amount = '${incoming ? '+' : '−'}${formatRm(entry.amountSen.abs())}';
    final when = entry.createdAt;
    // With large text the amount moves under the title instead of beside it.
    final stacked = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    final amountText = Text(
      amount,
      style: AppText.bodyStrong.copyWith(
        color: incoming ? AppColors.volt : AppColors.text,
      ),
    );
    final balanceText = Text(
      'Balance ${formatRm(entry.balanceAfterSen)}',
      style: AppText.caption,
    );
    return Semantics(
      container: true,
      child: Row(
        crossAxisAlignment: stacked
            ? CrossAxisAlignment.start
            : CrossAxisAlignment.center,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: incoming ? AppColors.voltSoft : AppColors.surfaceRaised,
              shape: BoxShape.circle,
            ),
            child: Icon(
              incoming ? Icons.add_rounded : Icons.bolt_rounded,
              size: 20,
              color: incoming ? AppColors.volt : AppColors.textMuted,
            ),
          ),
          const SizedBox(width: AppSpace.m),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(entry.title, style: AppText.bodyStrong),
                if (when != null)
                  Text(formatWhen(when), style: AppText.caption),
                if (stacked) ...[amountText, balanceText],
              ],
            ),
          ),
          if (!stacked) ...[
            const SizedBox(width: AppSpace.s),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [amountText, balanceText],
            ),
          ],
        ],
      ),
    );
  }
}

class _AccountCard extends StatelessWidget {
  const _AccountCard();

  Future<void> _confirmSignOut(BuildContext context) async {
    final auth = context.read<AuthController>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Sign out of JomCharge?'),
        content: const Text(
          'Your wallet stays with your account. Sign in again to use it.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Sign out'),
          ),
        ],
      ),
    );
    if (confirmed == true) await auth.signOut();
  }

  Future<void> _changePassword(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const ChangePasswordScreen()),
    );
    if (changed == true) {
      messenger.showSnackBar(
        const SnackBar(content: Text(passwordChangedMessage)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthController>().user;
    return AppCard(
      padding: const EdgeInsets.all(AppSpace.l),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.person_rounded, color: AppColors.textMuted),
              const SizedBox(width: AppSpace.m),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(user?.name ?? '', style: AppText.heading),
                    Text(user?.email ?? '', style: AppText.label),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.l),
          if (user?.isAdmin ?? false) ...[
            FilledButton.icon(
              key: const Key('admin-tools'),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const AdminScreen()),
              ),
              icon: const Icon(Icons.admin_panel_settings_rounded),
              label: const Text('Admin tools'),
            ),
            const SizedBox(height: AppSpace.s),
          ],
          OutlinedButton.icon(
            onPressed: () => _changePassword(context),
            icon: const Icon(Icons.password_rounded),
            label: const Text('Change password'),
          ),
          const SizedBox(height: AppSpace.s),
          OutlinedButton.icon(
            onPressed: () => _confirmSignOut(context),
            icon: const Icon(Icons.logout_rounded),
            label: const Text('Sign out'),
          ),
          const SizedBox(height: AppSpace.s),
          TextButton.icon(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const DeleteAccountScreen(),
              ),
            ),
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            icon: const Icon(Icons.delete_outline_rounded),
            label: const Text('Delete account'),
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
