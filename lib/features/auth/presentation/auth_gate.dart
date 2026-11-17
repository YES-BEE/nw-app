import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../app/app_theme.dart';
import '../../../app/app_settings.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../nfc/domain/nfc_service.dart';
import '../../../app/production_workspace.dart';
import '../../nfc/presentation/scan_page.dart';
import 'auth_controller.dart';
import 'change_password_page.dart';
import 'login_page.dart';

class AuthGate extends StatefulWidget {
  const AuthGate({
    required this.controller,
    required this.nfcService,
    this.settings = const AppSettings(),
    super.key,
  });

  final AuthController controller;
  final NfcService nfcService;
  final AppSettings? settings;

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(widget.controller.initialize());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) widget.controller.resume();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.controller.dispose();
    super.dispose();
  }

  Widget _home(AuthController auth, Widget scan) => auth.isStyleConfigurator
      ? ProductionWorkspace(
          auth: auth,
          settings: widget.settings ?? const AppSettings(),
        )
      : scan;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.controller,
    builder: (context, _) {
      final strings = AppLocalizations.of(context);
      final auth = widget.controller;
      return switch (auth.stage) {
        AuthStage.restoring => Scaffold(
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CircularProgressIndicator(),
                const SizedBox(height: 16),
                Text(
                  strings.restoringSession,
                  style: const TextStyle(color: AppColors.paper),
                ),
              ],
            ),
          ),
        ),
        AuthStage.signedOut => LoginPage(controller: auth),
        AuthStage.changePassword || AuthStage.finishingPasswordChange =>
          ChangePasswordPage(key: ValueKey(auth.stage), controller: auth),
        AuthStage.authenticated => _home(
          auth,
          ScanPage(
            service: widget.nfcService,
            logoutButton: IconButton(
              color: AppColors.paper,
              tooltip: strings.logout,
              onPressed: auth.busy
                  ? null
                  : () {
                      unawaited(widget.nfcService.cancel());
                      unawaited(auth.logout());
                    },
              icon: const Icon(Icons.logout, size: 20),
            ),
            changePasswordButton: TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: AppColors.paper),
              onPressed: auth.busy
                  ? null
                  : () {
                      unawaited(widget.nfcService.cancel());
                      auth.openPasswordChange();
                    },
              icon: const Icon(Icons.lock_reset, size: 20),
              label: Text(strings.changePassword),
            ),
          ),
        ),
      };
    },
  );
}
