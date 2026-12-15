import 'package:flutter_test/flutter_test.dart';
import 'package:jomcharge/models/battery_status.dart';
import 'package:jomcharge/services/vehicle_service.dart';

import 'helpers/test_app.dart';

/// Fails the first load, then works, like a dropped connection.
class _FlakyVehicleService implements VehicleService {
  int calls = 0;

  @override
  bool get isSample => true;

  @override
  Future<BatteryStatus> loadBattery() async {
    calls++;
    if (calls == 1) throw Exception('offline');
    return const BatteryStatus(
      percent: 50,
      rangeKm: 200,
      energyKwh: 30,
      capacityKwh: 60,
    );
  }
}

void main() {
  testWidgets('Retry loads the card again', (tester) async {
    final vehicle = _FlakyVehicleService();
    await pumpApp(tester, vehicle: vehicle);
    expect(find.text("Couldn't read the battery."), findsOneWidget);

    await tester.tap(find.text('Retry').first);
    await settle(tester);
    expect(vehicle.calls, 2);
    expect(find.text("Couldn't read the battery."), findsNothing);
    expect(find.text('50%'), findsOneWidget);
  });
}
