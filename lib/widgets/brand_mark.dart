import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// The JomCharge mark: a glowing volt circle with a bolt.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 56});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'JomCharge',
      image: true,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: AppColors.volt,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: AppColors.volt.withValues(alpha: 0.4),
              blurRadius: size * 0.4,
            ),
          ],
        ),
        child: Icon(
          Icons.bolt_rounded,
          color: AppColors.onVolt,
          size: size * 0.6,
        ),
      ),
    );
  }
}
