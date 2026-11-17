import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'app_settings.dart';
import '../features/auth/presentation/auth_controller.dart';
import '../features/styles/data/styles_repository.dart';
import '../features/styles/presentation/styles_controller.dart';
import '../features/styles/presentation/styles_page.dart';
import '../features/lots/data/lots_repository.dart';
import '../features/lots/presentation/lots_controller.dart';
import '../features/lots/presentation/lots_page.dart';

/// Composes the two features and owns their controller lifetimes and navigation.
class ProductionWorkspace extends StatefulWidget {
  const ProductionWorkspace({required this.auth, this.settings, super.key});
  final AuthController auth;
  final AppSettings? settings;

  @override
  State<ProductionWorkspace> createState() => _ProductionWorkspaceState();
}

class _ProductionWorkspaceState extends State<ProductionWorkspace> {
  late final StylesController _styles;
  LotsController? _lots;

  @override
  void initState() {
    super.initState();
    _styles = StylesController(
      repository: StylesRepository(widget.auth.lotRequest),
      pageSize: (widget.settings ?? const AppSettings()).stylePageSize,
    );
    unawaited(_styles.refresh());
  }

  void _viewLots(Map<String, Object?> style) {
    if (_lots != null) return;
    FocusScope.of(context).unfocus();
    final controller = LotsController(
      repository: LotsRepository(widget.auth.lotRequest),
      styleId: style['id'] as String,
      styleNumber: style['style_number']?.toString() ?? '—',
      pageSize: (widget.settings ?? const AppSettings()).lotPageSize,
    );
    setState(() => _lots = controller);
    unawaited(controller.refresh());
  }

  void _back() {
    final previous = _lots;
    setState(() => _lots = null);
    previous?.dispose();
  }

  void _logout() => unawaited(widget.auth.logout());

  @override
  void dispose() {
    _styles.dispose();
    _lots?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: _lots == null,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop && _lots != null) _back();
    },
    child: IndexedStack(
      index: _lots == null ? 0 : 1,
      children: [
        StylesPage(
          controller: _styles,
          onViewLots: _viewLots,
          onLogout: _logout,
        ),
        if (_lots case final controller?)
          LotsPage(
            key: ValueKey(controller.styleId),
            controller: controller,
            onBack: _back,
            onLogout: _logout,
          ),
      ],
    ),
  );
}
