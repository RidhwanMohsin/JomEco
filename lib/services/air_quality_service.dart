import '../models/air_quality.dart';
import 'sample_service.dart';

abstract interface class AirQualityService implements DataSource {
  Future<AirQuality> loadCurrent();
}

class SampleAirQualityService implements AirQualityService {
  const SampleAirQualityService({
    this.delay = const Duration(milliseconds: 900),
  });

  final Duration delay;

  @override
  bool get isSample => true;

  @override
  Future<AirQuality> loadCurrent() async {
    await Future<void>.delayed(delay);
    return const AirQuality(index: 42, area: 'Johor Bahru');
  }
}
