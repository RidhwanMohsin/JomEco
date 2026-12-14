import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Battery charge drawn as a row of cells; lit cells glow green.
class BatteryCells extends StatelessWidget {
  const BatteryCells({super.key, required this.percent, this.cells = 10});

  final int percent;
  final int cells;

  @override
  Widget build(BuildContext context) {
    final lit = (percent.clamp(0, 100) / 100 * cells).round();
    final color = percent <= 20 ? AppColors.amber : AppColors.volt;

    return Semantics(
      label: 'Battery $percent percent',
      excludeSemantics: true,
      child: Row(
        children: [
          for (var i = 0; i < cells; i++) ...[
            if (i > 0) const SizedBox(width: 3),
            Expanded(
              child: Container(
                height: 18,
                decoration: BoxDecoration(
                  color: i < lit ? color : AppColors.surfaceRaised,
                  borderRadius: BorderRadius.circular(4),
                  boxShadow: i < lit
                      ? [
                          BoxShadow(
                            color: color.withValues(alpha: 0.45),
                            blurRadius: 8,
                          ),
                        ]
                      : null,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
