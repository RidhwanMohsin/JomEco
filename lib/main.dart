import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'app.dart';
import 'services/app_services.dart';
import 'services/wallet_service.dart';
import 'state/wallet_controller.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    final licence = await rootBundle.loadString(
      'assets/fonts/plus_jakarta_sans/OFL.txt',
    );
    yield LicenseEntryWithLineBreaks(['Plus Jakarta Sans'], licence);
  });

  final wallet = WalletController(InMemoryWalletService())..load();
  runApp(JomChargeApp(services: AppServices.withSampleData(), wallet: wallet));
}
