import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Marks values that come from sample data, never live readings.
class SampleBadge extends StatelessWidget {
  const SampleBadge({super.key, this.label = 'Sample data'});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$label, not live',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpace.s,
          vertical: 3,
        ),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.chip),
          border: Border.all(color: AppColors.outline),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.science_outlined,
              size: 13,
              color: AppColors.textMuted,
            ),
            const SizedBox(width: AppSpace.xs),
            Flexible(child: Text(label, style: AppText.caption)),
          ],
        ),
      ),
    );
  }
}
