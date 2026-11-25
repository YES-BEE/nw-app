import '../l10n/generated/app_localizations.dart';
import '../features/nfc/presentation/nfc_sheet_route.dart';
import '../core/network/authenticated_api_client.dart';
import '../core/network/api_failure.dart';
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
import 'widgets/app_feedback.dart';
import '../features/lots/data/lots_repository.dart';
import '../features/lots/data/lot_dispatch_repository.dart';
import '../features/lots/presentation/lot_dispatch_messages.dart';
import '../features/lots/presentation/lots_controller.dart';
import '../features/lots/presentation/lots_page.dart';
import '../features/lots/data/trolley_link_repository.dart';
import '../features/lots/presentation/trolley_scan_sheet.dart';
import '../features/nfc/domain/nfc_service.dart';
import '../features/tags/data/tags_repository.dart';
import '../features/tags/presentation/tag_management_page.dart';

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
  bool _delinkingTrolley = false;
  bool _tagsOpen = false;

  @override
  void initState() {
    super.initState();
    widget.auth.addListener(_accessChanged);
    _styles = StylesController(
      repository: StylesRepository(
        widget.client.get,
        resolveMissingTotals: true,
      ),
      pageSize: widget.settings.stylePageSize,
    );
    unawaited(_styles.refresh());
  }

  void _accessChanged() {
    if (!mounted) return;
    setState(() {
      if (!widget.auth.canManageTags) _tagsOpen = false;
    });
  }

  @override
  void didUpdateWidget(covariant ProductionWorkspace oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.auth != widget.auth) {
      oldWidget.auth.removeListener(_accessChanged);
      widget.auth.addListener(_accessChanged);
      if (!widget.auth.canManageTags) _tagsOpen = false;
    }
  }

  void _openTags() {
    if (widget.auth.canManageTags) setState(() => _tagsOpen = true);
  }

  void _viewLots(ProductionStyle style) {
    if (_lots?.styleId == style.id) return;
    FocusScope.of(context).unfocus();
    final controller = LotsController(
      repository: LotsRepository(widget.client.get),
      dispatchRepository: LotDispatchRepository(widget.client),
      styleId: style.id,
      styleNumber: style.number,
      pageSize: widget.settings.lotPageSize,
      initialStageOnly: widget.auth.isStyleConfigurator,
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
    if (service == null ||
        owner == null ||
        owner.dispatching ||
        _trolleyLinkRoute != null) {
      return;
    }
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
        showAppFeedback(
          context,
          AppLocalizations.of(context).trolleyLinkSucceeded,
        );
      }
    } finally {
      _trolleyLinkRoute = null;
    }
  }

  Future<void> _delinkTrolley(Lot lot) async {
    final owner = _lots;
    if (owner == null ||
        owner.dispatching ||
        !lot.canDelink ||
        _delinkingTrolley) {
      return;
    }
    final labels = AppLocalizations.of(context);
    setState(() => _delinkingTrolley = true);
    var message = labels.trolleyDelinkSucceeded;
    try {
      final response = await widget.client.request(
        'lots/${Uri.encodeComponent(lot.id)}/trolley',
        method: 'DELETE',
      );
      final updated = Lot.fromJson(response);
      if (updated.id != lot.id || updated.linked) {
        message = labels.trolleyDelinkFailed;
      }
      if (mounted && identical(_lots, owner)) await owner.refresh();
    } on ApiFailure catch (error) {
      if (error.code == 'TROLLEY_MAPPING_NOT_ALLOWED') {
        message = labels.trolleyDelinkNotAllowed;
        if (mounted && identical(_lots, owner)) await owner.refresh();
      } else {
        message = labels.trolleyDelinkFailed;
      }
    } on Exception {
      message = labels.trolleyDelinkFailed;
    } finally {
      if (mounted) setState(() => _delinkingTrolley = false);
    }
    if (mounted && identical(_lots, owner)) {
      if (message == labels.trolleyDelinkSucceeded) {
        showAppFeedback(context, message);
      } else {
        showAppFeedback(context, message, isError: true);
      }
    }
  }

  Future<void> _dispatchLot(Lot lot) async {
    final owner = _lots;
    if (!widget.auth.isStyleConfigurator ||
        owner == null ||
        _delinkingTrolley) {
      return;
    }
    final labels = AppLocalizations.of(context);
    final receipt = await owner.dispatch(lot);
    if (!mounted || !identical(_lots, owner)) return;
    if (receipt != null) {
      showAppFeedback(context, labels.dispatchSucceeded(receipt.station));
    } else if (owner.dispatchFailure case final failure?) {
      showAppFeedback(context, failure.localize(labels), isError: true);
    }
  }

  void _logout() => unawaited(widget.auth.logout());

  @override
  void dispose() {
    widget.auth.removeListener(_accessChanged);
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
    canPop: _lots == null && !_tagsOpen,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop && _tagsOpen) {
        setState(() => _tagsOpen = false);
      } else if (!didPop && _lots != null) {
        _back();
      }
    },
    child: IndexedStack(
      index: _tagsOpen ? (_lots == null ? 1 : 2) : (_lots == null ? 0 : 1),
      children: [
        StylesPage(
          active: _lots == null && !_tagsOpen,
          controller: _styles,
          onViewLots: _viewLots,
          onLogout: _logout,
          headerActions: _tagActions(context),
        ),
        if (_lots case final controller?)
          LotsPage(
            active: !_tagsOpen,
            key: ValueKey(controller.styleId),
            controller: controller,
            onBack: _back,
            onLogout: _logout,
            headerActions: _tagActions(context),
            onChangeStyle: () => unawaited(_chooseStyle()),
            onLinkTrolley: widget.nfcService == null
                ? null
                : (lot) => unawaited(_linkTrolley(lot)),
            onDelinkTrolley: _delinkingTrolley
                ? null
                : (lot) => unawaited(_delinkTrolley(lot)),
            onDispatchLot: _delinkingTrolley || !widget.auth.isStyleConfigurator
                ? null
                : (lot) => unawaited(_dispatchLot(lot)),
          ),
        if (_tagsOpen)
          TagManagementPage(
            repository: TagsRepository(widget.client),
            service: widget.nfcService,
            pageSize: widget.settings.tagPageSize,
            onBack: () => setState(() => _tagsOpen = false),
            onLogout: _logout,
          ),
      ],
    ),
  );

  List<Widget> _tagActions(BuildContext context) => widget.auth.canManageTags
      ? [
          IconButton(
            tooltip: AppLocalizations.of(context).tagManagement,
            onPressed: _openTags,
            icon: const Icon(Icons.nfc),
          ),
        ]
      : const [];
}
