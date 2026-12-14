import 'package:flutter_test/flutter_test.dart';
import 'package:jomcharge/models/air_quality.dart';
import 'package:jomcharge/theme/app_theme.dart';
import 'package:jomcharge/theme/status_colors.dart';

void main() {
  test('operational and available statuses use the volt green', () {
    expect(colorForStatus('Operational'), AppColors.volt);
    expect(colorForStatus('Available'), AppColors.volt);
    expect(colorForStatus('  OPERATIONAL  '), AppColors.volt);
  });

  test('maintenance and planned statuses are amber', () {
    expect(colorForStatus('Maintenance'), AppColors.amber);
    expect(colorForStatus('Planned For Future Date'), AppColors.amber);
  });

  test('unavailable statuses are red, not green', () {
    expect(colorForStatus('Not Operational'), AppColors.danger);
    expect(colorForStatus('Temporarily Unavailable'), AppColors.danger);
    expect(colorForStatus('Offline'), AppColors.danger);
  });

  test('unknown or empty statuses are muted', () {
    expect(colorForStatus('Unknown'), AppColors.textMuted);
    expect(colorForStatus(''), AppColors.textMuted);
    expect(colorForStatus('Removed (Decommissioned)'), AppColors.textMuted);
  });

  test('air quality bands follow the Malaysian index', () {
    expect(AqiCategory.fromIndex(42), AqiCategory.good);
    expect(AqiCategory.fromIndex(50), AqiCategory.good);
    expect(AqiCategory.fromIndex(51), AqiCategory.moderate);
    expect(AqiCategory.fromIndex(150), AqiCategory.unhealthy);
    expect(AqiCategory.fromIndex(250), AqiCategory.veryUnhealthy);
    expect(AqiCategory.fromIndex(301), AqiCategory.hazardous);
  });
}
