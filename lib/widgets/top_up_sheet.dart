import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/account_api.dart';
import '../state/wallet_controller.dart';
import '../theme/app_theme.dart';
import '../utils/money.dart';
import 'sample_badge.dart';

/// Top-up amounts offered, in sen.
const List<int> topUpAmountsSen = [1000, 2000, 5000, 10000];

/// Shows the top-up sheet; confirms with a snackbar when money was added.
Future<void> showTopUpSheet(BuildContext context) async {
  final messenger = ScaffoldMessenger.of(context);
  final added = await showModalBottomSheet<int>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => const TopUpSheet(),
  );
  if (added == null) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(content: Text('Added ${formatRm(added)} to your wallet.')),
    );
}

class TopUpSheet extends StatefulWidget {
  const TopUpSheet({super.key});

  @override
  State<TopUpSheet> createState() => _TopUpSheetState();
}

class _TopUpSheetState extends State<TopUpSheet> {
  int _amountSen = topUpAmountsSen[1];
  bool _saving = false;
  String? _error;

  Future<void> _confirm() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await context.read<WalletController>().topUp(_amountSen);
      if (mounted) Navigator.of(context).pop(_amountSen);
    } on AccountApiException catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = error.message;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = "Couldn't add money. Try again.";
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isSample = context.watch<WalletController>().isSample;

    return SingleChildScrollView(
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
          const Text('Top up wallet', style: AppText.title),
          const SizedBox(height: AppSpace.xs),
          const Text('Choose an amount to add.', style: AppText.label),
          const SizedBox(height: AppSpace.xl),
          Wrap(
            spacing: AppSpace.s,
            runSpacing: AppSpace.s,
            children: [
              for (final amount in topUpAmountsSen)
                _AmountChoice(
                  amountSen: amount,
                  selected: amount == _amountSen,
                  onTap: _saving
                      ? null
                      : () => setState(() => _amountSen = amount),
                ),
            ],
          ),
          if (isSample) ...[
            const SizedBox(height: AppSpace.l),
            const SampleBadge(label: 'Sample top-up, no real payment is made'),
          ],
          if (_error != null) ...[
            const SizedBox(height: AppSpace.m),
            Text(
              _error!,
              style: AppText.bodyStrong.copyWith(color: AppColors.danger),
            ),
          ],
          const SizedBox(height: AppSpace.xl),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _saving ? null : _confirm,
              child: Text('Add ${formatRm(_amountSen)}'),
            ),
          ),
        ],
      ),
    );
  }
}

class _AmountChoice extends StatelessWidget {
  const _AmountChoice({
    required this.amountSen,
    required this.selected,
    required this.onTap,
  });

  final int amountSen;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: formatRm(amountSen),
      excludeSemantics: true,
      child: Material(
        color: selected ? AppColors.voltSoft : AppColors.surfaceRaised,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.control),
          side: BorderSide(
            color: selected ? AppColors.volt : AppColors.outline,
            width: 1.5,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.control),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minWidth: 96,
              minHeight: kLargeTapTarget,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.l),
              child: Center(
                widthFactor: 1,
                child: Text(
                  amountSen % 100 == 0
                      ? 'RM${amountSen ~/ 100}'
                      : formatRm(amountSen),
                  style: AppText.heading.copyWith(
                    color: selected ? AppColors.volt : AppColors.text,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
