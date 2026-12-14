import '../models/grid_mix.dart';
import 'sample_service.dart';

abstract interface class GridService implements DataSource {
  Future<GridMix> loadMix();
}

class SampleGridService implements GridService {
  const SampleGridService({this.delay = const Duration(milliseconds: 300)});

  final Duration delay;

  @override
  bool get isSample => true;

  @override
  Future<GridMix> loadMix() async {
    await Future<void>.delayed(delay);
    return const GridMix(
      renewablePercent: 62,
      solarPercent: 41,
      hydroPercent: 21,
      isOptimalTimeToCharge: true,
    );
  }
}
