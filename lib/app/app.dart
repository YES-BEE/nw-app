import 'package:material_ui/material_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    as flutter_l10n;

import '../features/nfc/domain/nfc_service.dart';
import '../features/auth/presentation/auth_controller.dart';
import '../features/auth/presentation/auth_gate.dart';
import '../l10n/generated/app_localizations.dart';
import 'app_theme.dart';

class NwPadApp extends StatelessWidget {
  const NwPadApp({
    required this.nfcService,
    required this.authController,
    this.locale,
    super.key,
  });

  final NfcService nfcService;
  final AuthController authController;
  final Locale? locale;

  @override
  Widget build(BuildContext context) => MaterialApp(
    onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
    locale: locale,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      flutter_l10n.GlobalMaterialLocalizations.delegate,
      ...GlobalMaterialLocalizations.delegates,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    debugShowCheckedModeBanner: false,
    theme: AppTheme.standard,
    home: AuthGate(controller: authController, nfcService: nfcService),
  );
}
