import '../../../core/network/authenticated_api_client.dart';

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../app/app_theme.dart';
import '../../../app/app_settings.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../nfc/domain/nfc_service.dart';
import '../../../app/production_workspace.dart';
import '../../nfc/presentation/nfc_home.dart';
import '../../lots/data/lot_receiving_repository.dart';
import '../../lots/presentation/lot_receiving_page.dart';
import 'auth_controller.dart';
import 'change_password_page.dart';
import 'login_page.dart';

class AuthGate extends StatefulWidget {
  const AuthGate({
    required this.controller,
    required this.nfcService,
    this.settings = const AppSettings(),
    required this.resourceClient,
    super.key,
  });

  final AuthController controller;
  final AuthenticatedApiClient resourceClient;
  final NfcService nfcService;
  final AppSettings settings;

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> with WidgetsBindingObserver {
  AuthStage? _lastStage;
  int? _lastRevision;

  void _accessChanged() {
    final auth = widget.controller;
    final discardRoutes =
        _lastStage == AuthStage.authenticated &&
        (auth.stage != AuthStage.authenticated ||
            auth.workspaceRevision != _lastRevision);
    _lastStage = auth.stage;
    _lastRevision = auth.workspaceRevision;
    if (discardRoutes) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.of(context).popUntil((route) => route.isFirst);
      });
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.controller.addListener(_accessChanged);
    _lastStage = widget.controller.stage;
    _lastRevision = widget.controller.workspaceRevision;
    unawaited(widget.controller.initialize());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) widget.controller.resume();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.controller.removeListener(_accessChanged);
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
        AuthStage.authenticated => KeyedSubtree(
          key: ValueKey(auth.workspaceRevision),
          child: auth.isStyleConfigurator
              ? ProductionWorkspace(
                  auth: auth,
                  client: widget.resourceClient,
                  nfcService: widget.nfcService,
                  settings: widget.settings,
                )
              : auth.isProcessManager
              ? LotReceivingPage(
                  enableLotPause: widget.settings.enableLotPause,
                  repository: LotReceivingRepository(widget.resourceClient),
                  service: widget.nfcService,
                  onLogout: () => unawaited(auth.logout()),
                )
              : NfcHome(
                  service: widget.nfcService,
                  onLogout: () => unawaited(auth.logout()),
                ),
        ),
      };
    },
  );
}
