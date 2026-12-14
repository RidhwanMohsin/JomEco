import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/charging_offer.dart';
import '../../services/account_api.dart';
import '../../services/app_services.dart';
import '../../state/wallet_controller.dart';
import '../../theme/app_theme.dart';
import '../../utils/money.dart';
import '../sample_badge.dart';

const String chargingStartedMessage = 'Charging Started!';

/// Opens the Start Charging dialog and, when paid, confirms with a snackbar.
Future<void> startChargingFlow(BuildContext context) async {
  final services = context.read<AppServices>();
  final messenger = ScaffoldMessenger.of(context);
  final started = await showDialog<bool>(
    context: context,
    builder: (_) => StartChargingDialog(
      offer: services.charging.offer,
      isSample: services.charging.isSample,
    ),
  );
  if (started != true) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      const SnackBar(
        backgroundColor: AppColors.volt,
        content: Row(
          children: [
            Icon(Icons.bolt_rounded, color: AppColors.onVolt),
            SizedBox(width: AppSpace.s),
            Expanded(
              child: Text(
                chargingStartedMessage,
                style: TextStyle(
                  color: AppColors.onVolt,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    );
}

class StartChargingDialog extends StatefulWidget {
  const StartChargingDialog({
    super.key,
    required this.offer,
    required this.isSample,
  });

  final ChargingOffer offer;
  final bool isSample;

  @override
  State<StartChargingDialog> createState() => _StartChargingDialogState();
}

class _StartChargingDialogState extends State<StartChargingDialog> {
  bool _paying = false;
  String? _error;

  Future<void> _pay(WalletController wallet) async {
    setState(() {
      _paying = true;
      _error = null;
    });
    try {
      final paid = await wallet.pay(widget.offer.unlockFeeSen);
      if (!mounted) return;
      if (paid) {
        Navigator.of(context).pop(true);
        return;
      }
    } on AccountApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Payment failed. Try again.');
    }
    if (mounted) setState(() => _paying = false);
  }

  @override
  Widget build(BuildContext context) {
    final wallet = context.watch<WalletController>();
    final fee = widget.offer.unlockFeeSen;
    final balance = wallet.balanceSen;
    final canAfford = wallet.canAfford(fee);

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
              decoration: const BoxDecoration(
                color: AppColors.voltSoft,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.bolt_rounded,
                color: AppColors.volt,
                size: 30,
              ),
            ),
            const SizedBox(height: AppSpace.l),
            const Text('Start charging', style: AppText.title),
            const SizedBox(height: AppSpace.m),
            const Text('Unlock connector?', style: AppText.heading),
            const SizedBox(height: AppSpace.xs),
            Text(
              'You pay ${formatRm(fee)} now to unlock the connector. Energy '
              'is billed at ${formatRm(widget.offer.pricePerKwhSen)} per kWh.',
              style: AppText.body.copyWith(color: AppColors.textMuted),
            ),
            const SizedBox(height: AppSpace.l),
            _PriceRow(
              label: 'Price per kWh',
              value: formatRm(widget.offer.pricePerKwhSen),
            ),
            _PriceRow(label: 'Unlock fee', value: formatRm(fee)),
            _PriceRow(
              label: 'Wallet balance',
              value: balance == null ? '…' : formatRm(balance),
              valueColor: canAfford ? AppColors.volt : AppColors.danger,
            ),
            if (balance != null && !canAfford) ...[
              const SizedBox(height: AppSpace.m),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(AppSpace.m),
                decoration: BoxDecoration(
                  color: AppColors.dangerSoft,
                  borderRadius: BorderRadius.circular(AppRadius.chip),
                ),
                child: Text(
                  'Balance too low. Top up at least '
                  '${formatRm(fee - balance)} in Wallet to start charging.',
                  style: AppText.bodyStrong.copyWith(color: AppColors.danger),
                ),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: AppSpace.m),
              Text(
                _error!,
                style: AppText.bodyStrong.copyWith(color: AppColors.danger),
              ),
            ],
            if (widget.isSample) ...[
              const SizedBox(height: AppSpace.m),
              const SampleBadge(
                label: 'Sample payment, no real money is charged',
              ),
            ],
            const SizedBox(height: AppSpace.xl),
            OverflowBar(
              alignment: MainAxisAlignment.end,
              spacing: AppSpace.s,
              overflowSpacing: AppSpace.s,
              overflowAlignment: OverflowBarAlignment.end,
              children: [
                TextButton(
                  onPressed: _paying
                      ? null
                      : () => Navigator.of(context).pop(false),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: canAfford && !_paying ? () => _pay(wallet) : null,
                  child: Text('Pay ${formatRm(fee)}'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PriceRow extends StatelessWidget {
  const _PriceRow({required this.label, required this.value, this.valueColor});

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(flex: 3, child: Text(label, style: AppText.label)),
          const SizedBox(width: AppSpace.m),
          Expanded(
            flex: 2,
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: AppText.bodyStrong.copyWith(color: valueColor),
            ),
          ),
        ],
      ),
    );
  }
}
