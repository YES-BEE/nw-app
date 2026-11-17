import '../l10n/generated/app_localizations.dart';
import '../features/nfc/presentation/nfc_sheet_route.dart';
import '../core/network/authenticated_api_client.dart';
import '../features/styles/domain/production_style.dart';
import '../features/lots/domain/lot.dart';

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
import '../features/lots/data/trolley_link_repository.dart';
import '../features/lots/presentation/trolley_scan_sheet.dart';
import '../features/nfc/domain/nfc_service.dart';

/// Composes the two features and owns their controller lifetimes and navigation.
class ProductionWorkspace extends StatefulWidget {
  const ProductionWorkspace({
    required this.auth,
    required this.client,
    this.settings = const AppSettings(),
    this.nfcService,
    super.key,
  });
  final AuthController auth;
  final AuthenticatedApiClient client;
  final AppSettings settings;
  final NfcService? nfcService;

  @override
  State<ProductionWorkspace> createState() => _ProductionWorkspaceState();
}

class _ProductionWorkspaceState extends State<ProductionWorkspace> {
  late final StylesController _styles;
  LotsController? _lots;
  ModalBottomSheetRoute<ProductionStyle>? _stylePickerRoute;
  StylesController? _stylePickerController;
  ModalBottomSheetRoute<Lot>? _trolleyLinkRoute;

  @override
  void initState() {
    super.initState();
    _styles = StylesController(
      repository: StylesRepository(widget.client.get),
      pageSize: widget.settings.stylePageSize,
    );
    unawaited(_styles.refresh());
  }

  void _viewLots(ProductionStyle style) {
    if (_lots?.styleId == style.id) return;
    FocusScope.of(context).unfocus();
    final controller = LotsController(
      repository: LotsRepository(widget.client.get),
      styleId: style.id,
      styleNumber: style.number,
      pageSize: widget.settings.lotPageSize,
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
      repository: StylesRepository(widget.client.get),
      pageSize: widget.settings.stylePageSize,
    );
    final route = ModalBottomSheetRoute<ProductionStyle>(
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
    ProductionStyle? selected;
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

  Future<void> _linkTrolley(Lot lot) async {
    final service = widget.nfcService;
    final owner = _lots;
    if (service == null || owner == null || _trolleyLinkRoute != null) return;
    FocusScope.of(context).unfocus();
    final route = nfcSheetRoute<Lot>(
      builder: (_) => TrolleyScanSheet(
        service: service,
        repository: TrolleyLinkRepository(
          (path, method, body) =>
              widget.client.request(path, method: method, body: body),
        ),
        lotId: lot.id,
        lotNumber: lot.number,
      ),
    );
    _trolleyLinkRoute = route;
    try {
      final updated = await Navigator.of(context).push(route);
      await route.completed;
      if (mounted && identical(_lots, owner) && updated != null) {
        unawaited(owner.updateLinkedLot(updated));
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            backgroundColor: const Color(0xFF10663F),
            shape: const RoundedRectangleBorder(borderRadius: AppTheme.radius),
            content: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.check_circle,
                  color: AppColors.paper,
                  size: 24,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    AppLocalizations.of(context).trolleyLinkSucceeded,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: AppColors.paper,
                      fontWeight: FontWeight.w600,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      }
    } finally {
      _trolleyLinkRoute = null;
    }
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
    final linkRoute = _trolleyLinkRoute;
    if (linkRoute != null && linkRoute.isActive) {
      scheduleMicrotask(() {
        if (linkRoute.isActive) linkRoute.navigator?.removeRoute(linkRoute);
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
            onLinkTrolley: widget.nfcService == null
                ? null
                : (lot) => unawaited(_linkTrolley(lot)),
          ),
      ],
    ),
  );
}
