import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/air_quality.dart';
import '../models/battery_status.dart';
import '../models/user_profile.dart';
import '../services/app_services.dart';
import '../state/wallet_controller.dart';
import '../theme/app_theme.dart';
import '../theme/status_colors.dart';
import '../utils/money.dart';
import '../widgets/app_card.dart';
import '../widgets/battery_cells.dart';
import '../widgets/big_number.dart';
import '../widgets/dialogs/grid_insights_dialog.dart';
import '../widgets/dialogs/start_charging_dialog.dart';
import '../widgets/sample_badge.dart';
import '../widgets/section_header.dart';
import '../widgets/state_views.dart';
import '../widgets/status_badge.dart';

/// "Good morning", "Good afternoon" or "Good evening" for [time].
String greetingFor(DateTime time) {
  if (time.hour >= 5 && time.hour < 12) return 'Good morning';
  if (time.hour >= 12 && time.hour < 18) return 'Good afternoon';
  return 'Good evening';
}

/// True when side-by-side layouts would be too cramped.
bool useStackedLayout(BuildContext context, double width) {
  final textScale = MediaQuery.textScalerOf(context).scale(1);
  return width < 340 || textScale > 1.3;
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.onOpenWallet});

  final VoidCallback onOpenWallet;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final AppServices _services = context.read<AppServices>();
  late Future<UserProfile> _profile = _services.profile.loadProfile();
  late Future<BatteryStatus> _battery = _services.vehicle.loadBattery();
  late Future<AirQuality> _airQuality = _services.airQuality.loadCurrent();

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
          _Header(
            greeting: greetingFor(_services.clock()),
            profile: _profile,
            onRetryProfile: () =>
                setState(() => _profile = _services.profile.loadProfile()),
            onOpenWallet: widget.onOpenWallet,
          ),
          const SizedBox(height: AppSpace.xxl),
          LayoutBuilder(
            builder: (context, constraints) {
              final battery = _BatteryCard(
                battery: _battery,
                isSample: _services.vehicle.isSample,
                onRetry: () =>
                    setState(() => _battery = _services.vehicle.loadBattery()),
              );
              final air = _AirQualityCard(
                airQuality: _airQuality,
                isSample: _services.airQuality.isSample,
                onRetry: () => setState(
                  () => _airQuality = _services.airQuality.loadCurrent(),
                ),
              );
              if (useStackedLayout(context, constraints.maxWidth)) {
                return Column(
                  children: [
                    battery,
                    const SizedBox(height: AppSpace.m),
                    air,
                  ],
                );
              }
              return IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: battery),
                    const SizedBox(width: AppSpace.m),
                    Expanded(child: air),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: AppSpace.xxxl),
          const SectionHeader('Eco actions'),
          LayoutBuilder(
            builder: (context, constraints) {
              final charge = _ActionTile(
                icon: Icons.bolt_rounded,
                title: 'Charge',
                subtitle: 'Start a session',
                highlighted: true,
                onTap: () => startChargingFlow(context),
              );
              final grid = _ActionTile(
                icon: Icons.solar_power_rounded,
                title: 'Grid Info',
                subtitle: "Today's energy mix",
                onTap: () => showGridInsightsDialog(context),
              );
              if (useStackedLayout(context, constraints.maxWidth)) {
                return Column(
                  children: [
                    charge,
                    const SizedBox(height: AppSpace.m),
                    grid,
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(child: charge),
                  const SizedBox(width: AppSpace.m),
                  Expanded(child: grid),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.greeting,
    required this.profile,
    required this.onRetryProfile,
    required this.onOpenWallet,
  });

  final String greeting;
  final Future<UserProfile> profile;
  final VoidCallback onRetryProfile;
  final VoidCallback onOpenWallet;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: AppSpace.l,
      runSpacing: AppSpace.l,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(greeting, style: AppText.label),
            const SizedBox(height: 2),
            FutureBuilder<UserProfile>(
              future: profile,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return TextButton(
                    onPressed: onRetryProfile,
                    child: const Text('Retry loading name'),
                  );
                }
                return Text(
                  snapshot.data?.firstName ?? '…',
                  style: AppText.title,
                );
              },
            ),
          ],
        ),
        _BalancePill(onTap: onOpenWallet),
      ],
    );
  }
}

class _BalancePill extends StatelessWidget {
  const _BalancePill({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final wallet = context.watch<WalletController>();
    final balance = wallet.balanceSen;
    final text = balance != null
        ? formatRm(balance)
        : wallet.hasError
        ? 'Unavailable'
        : '…';

    return Semantics(
      button: true,
      label:
          'Wallet balance $text${wallet.isSample ? ', sample' : ''}. Open wallet',
      excludeSemantics: true,
      child: Material(
        color: AppColors.surfaceRaised,
        borderRadius: BorderRadius.circular(AppRadius.control),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.control),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: kLargeTapTarget),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpace.l,
                vertical: AppSpace.s,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.account_balance_wallet_rounded,
                    color: AppColors.volt,
                    size: 22,
                  ),
                  const SizedBox(width: AppSpace.s),
                  Flexible(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            key: const Key('home-balance'),
                            text,
                            style: AppText.heading.copyWith(
                              color: AppColors.volt,
                            ),
                          ),
                        ),
                        Text(
                          wallet.isSample ? 'Sample balance' : 'Balance',
                          style: AppText.caption,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CardTitle extends StatelessWidget {
  const _CardTitle({
    required this.icon,
    required this.color,
    required this.title,
  });

  final IconData icon;
  final Color color;
  final String title;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: color, size: 20),
        const SizedBox(width: AppSpace.s),
        Expanded(child: Text(title, style: AppText.label)),
      ],
    );
  }
}

class _BatteryCard extends StatelessWidget {
  const _BatteryCard({
    required this.battery,
    required this.isSample,
    required this.onRetry,
  });

  final Future<BatteryStatus> battery;
  final bool isSample;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: FutureBuilder<BatteryStatus>(
        future: battery,
        builder: (context, snapshot) {
          final status = snapshot.data;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _CardTitle(
                icon: Icons.battery_charging_full_rounded,
                color: AppColors.volt,
                title: 'Battery',
              ),
              const SizedBox(height: AppSpace.m),
              if (snapshot.hasError)
                InlineError(
                  message: "Couldn't read the battery.",
                  onRetry: onRetry,
                )
              else if (status == null)
                const InlineLoading(message: 'Reading battery…')
              else ...[
                BigNumber(value: '${status.rangeKm}', unit: 'km'),
                const Text('Estimated range', style: AppText.caption),
                const SizedBox(height: AppSpace.l),
                BatteryCells(percent: status.percent),
                const SizedBox(height: AppSpace.s),
                Text('${status.percent}%', style: AppText.bodyStrong),
                Text(
                  '${status.energyKwh.toStringAsFixed(1)} of '
                  '${status.capacityKwh.toStringAsFixed(1)} kWh',
                  style: AppText.caption,
                ),
                if (isSample) ...[
                  const SizedBox(height: AppSpace.m),
                  const SampleBadge(),
                ],
              ],
            ],
          );
        },
      ),
    );
  }
}

class _AirQualityCard extends StatelessWidget {
  const _AirQualityCard({
    required this.airQuality,
    required this.isSample,
    required this.onRetry,
  });

  final Future<AirQuality> airQuality;
  final bool isSample;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: FutureBuilder<AirQuality>(
        future: airQuality,
        builder: (context, snapshot) {
          final reading = snapshot.data;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _CardTitle(
                icon: Icons.air_rounded,
                color: AppColors.sky,
                title: 'Air quality',
              ),
              const SizedBox(height: AppSpace.m),
              if (snapshot.hasError)
                InlineError(
                  message: "Couldn't load air quality.",
                  onRetry: onRetry,
                )
              else if (reading == null)
                const InlineLoading(message: 'Checking air quality…')
              else ...[
                BigNumber(
                  value: '${reading.index}',
                  unit: 'AQI',
                  color: colorForAqi(reading.category),
                ),
                const Text(
                  "Malaysia's Air Pollutant Index",
                  style: AppText.caption,
                ),
                const SizedBox(height: AppSpace.l),
                StatusBadge(
                  label: reading.category.label,
                  color: colorForAqi(reading.category),
                ),
                const SizedBox(height: AppSpace.s),
                Text(reading.area, style: AppText.caption),
                if (isSample) ...[
                  const SizedBox(height: AppSpace.m),
                  const SampleBadge(),
                ],
              ],
            ],
          );
        },
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.highlighted = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final foreground = highlighted ? AppColors.onVolt : AppColors.text;
    final secondary = highlighted
        ? AppColors.onVolt.withValues(alpha: 0.75)
        : AppColors.textMuted;

    return Semantics(
      button: true,
      label: '$title. $subtitle',
      excludeSemantics: true,
      child: Material(
        color: highlighted ? AppColors.volt : AppColors.surfaceRaised,
        borderRadius: BorderRadius.circular(AppRadius.card),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.card),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 112),
            child: Padding(
              padding: const EdgeInsets.all(AppSpace.l),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Icon(icon, color: foreground, size: 30),
                  const SizedBox(height: AppSpace.m),
                  Text(
                    title,
                    style: AppText.heading.copyWith(color: foreground),
                  ),
                  Text(
                    subtitle,
                    style: AppText.caption.copyWith(color: secondary),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
