import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Small inline loading state.
class InlineLoading extends StatelessWidget {
  const InlineLoading({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const SizedBox.square(
          dimension: 18,
          child: CircularProgressIndicator(strokeWidth: 2.5),
        ),
        const SizedBox(width: AppSpace.m),
        Expanded(child: Text(message, style: AppText.label)),
      ],
    );
  }
}

/// Inline error with a retry action.
class InlineError extends StatelessWidget {
  const InlineError({super.key, required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(message, style: AppText.label.copyWith(color: AppColors.danger)),
        const SizedBox(height: AppSpace.s),
        TextButton.icon(
          onPressed: onRetry,
          icon: const Icon(Icons.refresh_rounded, size: 20),
          label: const Text('Retry'),
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.m),
            foregroundColor: AppColors.volt,
          ),
        ),
      ],
    );
  }
}
