import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'app.dart';
import 'services/app_services.dart';
import 'services/token_store.dart';
import 'state/auth_controller.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    final licence = await rootBundle.loadString(
      'assets/fonts/plus_jakarta_sans/OFL.txt',
    );
    yield LicenseEntryWithLineBreaks(['Plus Jakarta Sans'], licence);
  });

  final services = AppServices.withSampleData();
  final auth = AuthController(
    api: services.accountApi,
    tokens: const SecureTokenStore(),
  )..restore();
  runApp(JomChargeApp(services: services, auth: auth));
}
