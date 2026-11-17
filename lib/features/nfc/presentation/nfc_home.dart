import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../app/app_theme.dart';
import '../../../app/widgets/workspace_scaffold.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../domain/nfc_service.dart';
import 'nfc_sheet_route.dart';
import 'scan_sheet.dart';

/// Account landing screen; all scanner interaction lives in the bottom sheet.
class NfcHome extends StatefulWidget {
  const NfcHome({
    required this.service,
    required this.onLogout,
    required this.onChangePassword,
    super.key,
  });
  final NfcService service;
  final VoidCallback onLogout;
  final VoidCallback onChangePassword;
  @override
  State<NfcHome> createState() => _NfcHomeState();
}

class _NfcHomeState extends State<NfcHome> {
  ModalBottomSheetRoute<void>? _route;
  Future<void> _scan() async {
    if (_route != null) return;
    final route = nfcSheetRoute<void>(
      builder: (_) => ScanSheet(service: widget.service, autoStart: true),
    );
    _route = route;
    try {
      await Navigator.of(context).push(route);
      await route.completed;
    } finally {
      _route = null;
    }
  }

  @override
  void dispose() {
    final route = _route;
    if (route != null && route.isActive) {
      scheduleMicrotask(() {
        if (route.isActive) route.navigator?.removeRoute(route);
      });
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    return WorkspaceScaffold(
      onLogout: widget.onLogout,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                strings.scanTitle,
                textAlign: TextAlign.center,
                style: Theme.of(
                  context,
                ).textTheme.headlineSmall?.copyWith(color: AppColors.paper),
              ),
              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: () => unawaited(_scan()),
                icon: const Icon(Icons.nfc),
                label: Text(strings.scanTag),
              ),
              const SizedBox(height: 16),
              TextButton.icon(
                onPressed: widget.onChangePassword,
                style: TextButton.styleFrom(foregroundColor: AppColors.paper),
                icon: const Icon(Icons.lock_reset),
                label: Text(strings.changePassword),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
