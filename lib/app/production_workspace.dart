import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'app_settings.dart';
import '../features/auth/presentation/auth_controller.dart';
import '../features/styles/data/styles_repository.dart';
import '../features/styles/presentation/styles_controller.dart';
import '../features/styles/presentation/styles_page.dart';
import '../features/styles/presentation/style_picker_sheet.dart';
import 'app_theme.dart';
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
  ModalBottomSheetRoute<Map<String, Object?>>? _stylePickerRoute;
  StylesController? _stylePickerController;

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
    if (_lots?.styleId == style['id']) return;
    FocusScope.of(context).unfocus();
    final controller = LotsController(
      repository: LotsRepository(widget.auth.lotRequest),
      styleId: style['id'] as String,
      styleNumber: style['style_number']?.toString() ?? '—',
      pageSize: (widget.settings ?? const AppSettings()).lotPageSize,
    );
    final previous = _lots;
    setState(() => _lots = controller);
    previous?.dispose();
    unawaited(controller.refresh());
  }

  Future<void> _chooseStyle() async {
    final lots = _lots;
    if (lots == null || _stylePickerRoute != null) return;
    FocusScope.of(context).unfocus();
    final picker = StylesController(
      repository: StylesRepository(widget.auth.lotRequest),
      pageSize: (widget.settings ?? const AppSettings()).stylePageSize,
    );
    final route = ModalBottomSheetRoute<Map<String, Object?>>(
      builder: (_) =>
          StylePickerSheet(controller: picker, selectedStyleId: lots.styleId),
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: AppColors.background,
    );
    _stylePickerController = picker;
    _stylePickerRoute = route;
    unawaited(picker.refresh());
    Map<String, Object?>? selected;
    try {
      selected = await Navigator.of(context).push(route);
    } finally {
      if (identical(_stylePickerController, picker)) {
        picker.dispose();
        _stylePickerController = null;
      }
      _stylePickerRoute = null;
    }
    if (mounted && selected != null) _viewLots(selected);
  }

  void _back() {
    final previous = _lots;
    setState(() => _lots = null);
    previous?.dispose();
  }

  void _logout() => unawaited(widget.auth.logout());

  @override
  void dispose() {
    _stylePickerController?.dispose();
    _stylePickerController = null;
    final pickerRoute = _stylePickerRoute;
    if (pickerRoute != null && pickerRoute.isActive) {
      scheduleMicrotask(() {
        if (pickerRoute.isActive) {
          pickerRoute.navigator?.removeRoute(pickerRoute);
        }
      });
    }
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
          active: _lots == null,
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
            onChangeStyle: () => unawaited(_chooseStyle()),
          ),
      ],
    ),
  );
}
