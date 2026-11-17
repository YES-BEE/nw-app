import 'core/network/authenticated_api_client.dart';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'app/app.dart';
import 'app/app_settings.dart';
import 'features/auth/data/http_auth_api.dart';
import 'features/auth/data/run_session_store.dart';
import 'features/auth/data/secure_session_store.dart';
import 'features/auth/presentation/auth_controller.dart';
import 'features/nfc/data/platform_nfc_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    final license = await rootBundle.loadString('assets/fonts/OFL.txt');
    yield LicenseEntryWithLineBreaks(['Inter'], license);
  });
  final api = await HttpAuthApi.fromConfiguration();
  final settings = await AppSettings.fromConfiguration();
  final auth = AuthController(
    api: api,
    store: RunSessionStore(
      previousStore: SecureSessionStore(scope: '${api.baseUrl}/${api.version}'),
    ),
  );
  runApp(
    NwPadApp(
      settings: settings,
      nfcService: PlatformNfcService(),
      authController: auth,
      resourceClient: AuthenticatedApiClient(transport: api, session: auth),
    ),
  );
}
