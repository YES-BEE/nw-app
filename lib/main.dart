import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'app/app.dart';
import 'features/auth/data/http_auth_api.dart';
import 'features/auth/data/secure_session_store.dart';
import 'features/auth/presentation/auth_controller.dart';
import 'features/nfc/data/platform_nfc_service.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    final license = await rootBundle.loadString('assets/fonts/OFL.txt');
    yield LicenseEntryWithLineBreaks(['Inter'], license);
  });
  final api = HttpAuthApi.fromEnvironment();
  runApp(
    NwPadApp(
      nfcService: PlatformNfcService(),
      authController: AuthController(
        api: api,
        store: SecureSessionStore(scope: '${api.baseUrl}/${api.version}'),
      ),
    ),
  );
}
