import 'package:flutter/material.dart';

import '../models/air_quality.dart';
import 'app_theme.dart';

/// Colour for a station status (case-insensitive).
Color colorForStatus(String status) {
  final normalizedStatus = status.trim().toLowerCase();
  if (normalizedStatus.contains('maintenance') ||
      normalizedStatus.contains('planned')) {
    return AppColors.amber;
  }
  if (normalizedStatus.contains('not operational') ||
      normalizedStatus.contains('unavailable') ||
      normalizedStatus.contains('offline')) {
    return AppColors.danger;
  }
  if (normalizedStatus.contains('operational') ||
      normalizedStatus.contains('available')) {
    return AppColors.volt;
  }
  return AppColors.textMuted;
}

Color colorForAqi(AqiCategory category) => switch (category) {
  AqiCategory.good => AppColors.volt,
  AqiCategory.moderate => AppColors.amber,
  AqiCategory.unhealthy => const Color(0xFFFF8A4C),
  AqiCategory.veryUnhealthy => AppColors.danger,
  AqiCategory.hazardous => const Color(0xFFD36BFF),
};
