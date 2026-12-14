import '../models/charging_offer.dart';
import '../models/connector_info.dart';
import 'sample_service.dart';

abstract interface class ChargingService implements DataSource {
  Future<List<ConnectorInfo>> loadConnectors();
  ChargingOffer get offer;
}

class SampleChargingService implements ChargingService {
  const SampleChargingService({this.delay = const Duration(milliseconds: 300)});

  final Duration delay;

  @override
  bool get isSample => true;

  @override
  ChargingOffer get offer =>
      const ChargingOffer(pricePerKwhSen: 130, unlockFeeSen: 500);

  @override
  Future<List<ConnectorInfo>> loadConnectors() async {
    await Future<void>.delayed(delay);
    return const [
      ConnectorInfo(
        name: 'CCS2',
        currentType: 'DC',
        powerKw: 350,
        isAvailable: false,
      ),
      ConnectorInfo(
        name: 'Type 2',
        currentType: 'AC',
        powerKw: 22,
        isAvailable: true,
      ),
    ];
  }
}
