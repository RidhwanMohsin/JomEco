import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// A large value with a small unit, scaled down to fit narrow cards.
class BigNumber extends StatelessWidget {
  const BigNumber({super.key, required this.value, this.unit, this.color});

  final String value;
  final String? unit;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: value,
              style: AppText.display.copyWith(color: color),
            ),
            if (unit != null)
              TextSpan(
                text: ' $unit',
                style: AppText.heading.copyWith(color: AppColors.textMuted),
              ),
          ],
        ),
        maxLines: 1,
      ),
    );
  }
}
