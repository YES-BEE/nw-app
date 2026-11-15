import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../app/app_theme.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../nfc/domain/nfc_service.dart';
import '../../nfc/presentation/scan_page.dart';
import 'auth_controller.dart';
import 'change_password_page.dart';
import 'login_page.dart';

enum _AccountAction { changePassword, logout }

class AuthGate extends StatefulWidget {
  const AuthGate({
    required this.controller,
    required this.nfcService,
    super.key,
  });

  final AuthController controller;
  final NfcService nfcService;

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
        AuthStage.authenticated => ScanPage(
          service: widget.nfcService,
          accountMenu: PopupMenuButton<_AccountAction>(
            tooltip: strings.accountMenu,
            enabled: !auth.busy,
            icon: const Icon(Icons.account_circle_outlined),
            onSelected: (action) {
              unawaited(widget.nfcService.cancel());
              switch (action) {
                case _AccountAction.changePassword:
                  auth.openPasswordChange();
                case _AccountAction.logout:
                  unawaited(auth.logout());
              }
            },
            itemBuilder: (context) => [
              PopupMenuItem<_AccountAction>(
                enabled: false,
                child: Text(auth.displayName),
              ),
              const PopupMenuDivider(),
              PopupMenuItem(
                value: _AccountAction.changePassword,
                child: Text(strings.changePassword),
              ),
              PopupMenuItem(
                value: _AccountAction.logout,
                child: Text(strings.logout),
              ),
            ],
          ),
        ),
      };
    },
  );
}
