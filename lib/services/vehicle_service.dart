import '../models/battery_status.dart';
import 'sample_service.dart';

abstract interface class VehicleService implements DataSource {
  Future<BatteryStatus> loadBattery();
}

class SampleVehicleService implements VehicleService {
  const SampleVehicleService({this.delay = const Duration(milliseconds: 300)});

  final Duration delay;

  @override
  bool get isSample => true;

  @override
  Future<BatteryStatus> loadBattery() async {
    await Future<void>.delayed(delay);
    return const BatteryStatus(
      percent: 78,
      rangeKm: 312,
      energyKwh: 60.4,
      capacityKwh: 77.4,
    );
  }
}
