import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../../../app/app_theme.dart';
import '../../../app/widgets/listing_widgets.dart';
import '../../../app/widgets/infinite_scroll_view.dart';
import '../../../app/widgets/workspace_scaffold.dart';
import '../../../app/widgets/app_feedback.dart';
import '../../../core/network/api_failure.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../nfc/domain/nfc_service.dart';
import '../../nfc/presentation/nfc_sheet_route.dart';
import '../../nfc/presentation/scan_processing.dart';
import '../../nfc/presentation/scan_sheet.dart';
import '../../notifications/presentation/notifications_controller.dart';
import '../../notifications/presentation/widgets/notification_count.dart';
import '../../notifications/domain/app_notification.dart';
import '../../notifications/domain/manager_lot_filter.dart';
import '../data/lot_receiving_repository.dart';
import '../domain/incoming_lot.dart';
import '../domain/lot.dart';
import '../domain/placement_scan.dart';
import 'process_manager_dispatch_controller.dart';
import 'lot_dispatch_messages.dart';
import 'trolley_scan_sheet.dart';
import 'widgets/process_manager_dispatch_card.dart';
import 'widgets/incoming_lot_card.dart';
import 'widgets/process_manager_work_card.dart';
import 'widgets/lot_card_stage.dart';
import 'widgets/cancelled_lot_card.dart';

class LotReceivingPage extends StatefulWidget {
  const LotReceivingPage({
    required this.repository,
    required this.service,
    required this.onLogout,
    this.enableLotPause = false,
    super.key,
  });
  final LotReceivingRepository repository;
  final NfcService service;
  final VoidCallback onLogout;
  final bool enableLotPause;
  @override
  State<LotReceivingPage> createState() => _LotReceivingPageState();
}

class _LotReceivingPageState extends State<LotReceivingPage>
    with WidgetsBindingObserver {
  late final NotificationsController _feed;
  late final ProcessManagerDispatchController _dispatch;
  late final Listenable _changes;
  bool get _busy => _receiving || _dispatch.busy || _processingWork;
  bool _processingWork = false;
  final _search = TextEditingController();
  final _received = <String>{};
  final _placementScans = <String, PlacementScan>{};
  int _scanRevision = 0;
  bool _receiving = false;
  String? _receivingVisitId;
  Timer? _notificationPoll;
  ModalBottomSheetRoute<bool>? _scanRoute;
  ModalBottomSheetRoute<Lot>? _linkRoute;
  List<AppNotification> get _cancelled =>
      _feed.itemsByLot.where((item) => item.cancelled).toList();
  List<AppNotification> get _working => _feed.itemsByLot
      .where(
        (item) =>
            item.working &&
            !_dispatch.wasDispatched(item.lotId!, visitId: item.visitId),
      )
      .toList();

  List<AppNotification> get _ready {
    final lots = <String, AppNotification>{};
    for (final item in _feed.itemsByLot) {
      if (item.readyForDispatch &&
          !_dispatch.wasDispatched(item.lotId!, visitId: item.visitId)) {
        lots[item.lotId!] = item;
      }
    }
    return lots.values.toList();
  }

  List<IncomingLot> get _incoming {
    final lots = <String, IncomingLot>{};
    for (final item in _feed.itemsByLot) {
      final lot = LotReceivingRepository.incoming(item);
      if (lot != null &&
          !_received.contains(lot.visitId) &&
          !_dispatch.wasDispatched(lot.lotId, visitId: lot.visitId)) {
        lots[lot.visitId] = lot;
      }
    }
    return lots.values.toList();
  }

  @override
  void initState() {
    super.initState();
    _feed = NotificationsController(widget.repository.notificationRepository);
    _feed.addListener(_prunePlacementScans);
    _dispatch = ProcessManagerDispatchController(
      widget.repository.dispatchRepository,
    );
    _changes = Listenable.merge([_feed, _dispatch]);
    WidgetsBinding.instance.addObserver(this);
    _startPolling();
    unawaited(_feed.load(reset: true));
  }

  void _startPolling() {
    _notificationPoll?.cancel();
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    if (lifecycle != null && lifecycle != AppLifecycleState.resumed) return;
    _notificationPoll = Timer.periodic(const Duration(seconds: 15), (_) {
      if (!_busy && !_feed.loading) {
        unawaited(_feed.load(reset: true, background: true));
      }
    });
  }

  void _prunePlacementScans() {
    // Query changes and failed refreshes are not evidence that a lot moved.
    if (_scanRevision == _feed.revision) return;
    _scanRevision = _feed.revision;
    for (final item in _feed.itemsByLot) {
      _placementScans.removeWhere(
        (_, scan) =>
            scan.lotId == item.lotId &&
            (scan.visitId != item.visitId ||
                item.locationType != 'PROCESS_AREA' ||
                !item.processes.any(
                  (process) =>
                      process.id == scan.executionId &&
                      process.status == 'PENDING',
                )),
      );
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _startPolling();
      if (!_busy) unawaited(_feed.load(reset: true, background: true));
    } else {
      _notificationPoll?.cancel();
    }
  }

  void _removeOwnedRoute(ModalRoute<dynamic>? route) {
    if (route != null && route.isActive) {
      scheduleMicrotask(() {
        if (route.isActive) route.navigator?.removeRoute(route);
      });
    }
  }

  @override
  void dispose() {
    _search.dispose();
    _notificationPoll?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _removeOwnedRoute(_scanRoute);
    _removeOwnedRoute(_linkRoute);
    _feed.removeListener(_prunePlacementScans);
    _feed.dispose();
    _dispatch.dispose();
    super.dispose();
  }

  Future<bool> _scan(
    String title,
    Future<void> Function(String uid) action, {
    String? successMessage,
  }) async {
    final route = nfcSheetRoute<bool>(
      builder: (sheetContext) => ScanSheet(
        service: widget.service,
        title: title,
        autoStart: true,
        processResult: (scan) async {
          final labels = AppLocalizations.of(sheetContext);
          try {
            await action(scan.identifier);
          } on ScanCancelled {
            rethrow;
          } on ApiFailure {
            rethrow;
          } on Exception {
            throw ScanProcessingFailure(labels.receiveFailed);
          }
          if (sheetContext.mounted) Navigator.pop(sheetContext, true);
          return successMessage ?? labels.receiveSucceeded;
        },
      ),
    );
    _scanRoute = route;
    try {
      final result = await Navigator.of(context).push(route);
      await route.completed;
      return result == true;
    } finally {
      _scanRoute = null;
    }
  }

  Future<void> _receive(IncomingLot lot) async {
    if (_busy) return;
    final labels = AppLocalizations.of(context);
    setState(() {
      _receiving = true;
      _receivingVisitId = lot.visitId;
    });
    try {
      final item = _feed.itemsByLot.firstWhere(
        (item) => item.visitId == lot.visitId,
      );
      final received = await _scan(labels.receiveScanDestination, (uid) async {
        final scan = await widget.repository.receive(
          lot,
          uid,
          processes: item.processes,
        );
        if (mounted && scan != null) _placementScans[lot.visitId] = scan;
      });
      if (!mounted || !received) return;
      setState(() {
        _received.add(lot.visitId);
      });
      await _feed.load(reset: true);
      if (!mounted) return;
      showAppFeedback(context, labels.receiveSucceeded);
    } finally {
      if (mounted) {
        setState(() {
          _receiving = false;
          _receivingVisitId = null;
        });
      }
    }
  }

  Future<void> _linkTrolley(AppNotification item) async {
    if (_busy) return;
    setState(() => _receiving = true);
    final route = nfcSheetRoute<Lot>(
      builder: (_) => TrolleyScanSheet(
        service: widget.service,
        repository: widget.repository.trolleyLinkRepository,
        lotId: item.lotId!,
        lotNumber: item.lotNumber!,
      ),
    );
    _linkRoute = route;
    try {
      final linked = await Navigator.of(context).push(route);
      await route.completed;
      if (mounted && linked != null) {
        await _feed.load(reset: true);
        if (mounted) {
          showAppFeedback(
            context,
            AppLocalizations.of(context).trolleyLinkSucceeded,
          );
        }
      }
    } finally {
      _linkRoute = null;
      if (mounted) setState(() => _receiving = false);
    }
  }

  Future<void> _dispatchLot(AppNotification item) async {
    if (_busy || !item.readyForDispatch || item.trolleyId == null) return;
    final receipt = await _dispatch.dispatch(
      item.lotId!,
      visitId: item.visitId,
    );
    if (!mounted) return;
    final labels = AppLocalizations.of(context);
    final message = receipt != null
        ? labels.dispatchSucceeded(receipt.station)
        : _dispatch.failure?.localize(labels);
    if (message != null) {
      showAppFeedback(context, message, isError: receipt == null);
    }
    await _feed.load(reset: true);
  }

  Future<void> _retrieve(AppNotification item) async {
    if (_busy || item.locationId == null) return;
    setState(() => _receiving = true);
    try {
      final labels = AppLocalizations.of(context);
      final retrieved = await _scan(
        labels.scanTrolleyToRetrieve,
        (uid) => widget.repository.retrieve(item.lotId!, item.locationId!, uid),
        successMessage: labels.storageRetrieveSucceeded,
      );
      if (mounted) {
        await _feed.load(reset: true);
        if (mounted && retrieved) {
          showAppFeedback(context, labels.storageRetrieveSucceeded);
        }
      }
    } finally {
      if (mounted) setState(() => _receiving = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _changes,
    builder: (context, _) {
      final labels = AppLocalizations.of(context);
      final lots = _incoming;
      final ready = _ready;
      final working = _working;
      final cancelled = _cancelled;
      String filterLabel(ManagerLotFilter filter) => switch (filter) {
        ManagerLotFilter.all => labels.allLotStates,
        ManagerLotFilter.incoming => LotCardStage.incoming.label(labels),
        ManagerLotFilter.atStation => LotCardStage.ready.label(labels),
        ManagerLotFilter.inProcess => LotCardStage.running.label(labels),
        ManagerLotFilter.paused => LotCardStage.paused.label(labels),
        ManagerLotFilter.inStorage => LotCardStage.storage.label(labels),
        ManagerLotFilter.atQc => labels.managerAtQcFilter,
        ManagerLotFilter.readyToDispatch => LotCardStage.dispatch.label(labels),
        ManagerLotFilter.cancelled => labels.statusCancelled,
      };
      final details = {for (final item in _feed.itemsByLot) item.lotId: item};
      final locations = {
        for (final item in _feed.itemsByLot) item.lotId: item.locationType,
      };
      final locationNames = {
        for (final item in _feed.itemsByLot) item.lotId: item.locationName,
      };
      return WorkspaceScaffold(
        onLogout: widget.onLogout,
        headerActions: [
          NotificationCount(
            count:
                lots.length + ready.length + working.length + cancelled.length,
          ),
        ],
        body: RefreshIndicator(
          onRefresh: () =>
              _busy ? Future<void>.value() : _feed.load(reset: true),
          child: InfiniteScrollView(
            key: PageStorageKey('manager-${_feed.filter.name}'),
            active: !_busy,
            showScrollToTop: true,
            canLoadMore:
                _feed.hasMore && !_feed.loading && !_feed.failed && !_busy,
            onLoadMore: () => _feed.load(),
            slivers: [
              SliverToBoxAdapter(
                child: Column(
                  children: [
                    ListingHeader(
                      title: labels.processManagerLotsTitle,
                      description: labels.processManagerLotsDescription,
                      onRefresh: _feed.loading || _feed.searching || _busy
                          ? null
                          : () => _feed.load(reset: true),
                      refreshing:
                          _feed.loading &&
                          _feed.refreshing &&
                          !_feed.backgroundRefresh &&
                          _feed.items.isNotEmpty,
                    ),
                    ListingSearchField(
                      controller: _search,
                      hint: labels.searchNotifications,
                      loadingLabel: labels.searchingNotifications,
                      onChanged: _feed.searchNotifications,
                      searching: _feed.searching,
                    ),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      child: Row(
                        children: [
                          for (final filter in ManagerLotFilter.values) ...[
                            if (filter != ManagerLotFilter.all)
                              const SizedBox(width: 8),
                            ListingFilterChip(
                              label: filterLabel(filter),
                              selected: _feed.filter == filter,
                              onSelected: _busy
                                  ? null
                                  : () => unawaited(_feed.setFilter(filter)),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (_feed.failed && _feed.items.isEmpty)
                SliverToBoxAdapter(
                  child: ListingPaginationFooter(
                    error: labels.incomingLotsFailed,
                    onRetry: _feed.loading ? null : _feed.retry,
                  ),
                ),
              if (!_feed.searching &&
                  (!_feed.loading || _feed.backgroundRefresh) &&
                  !_feed.hasMore &&
                  lots.isEmpty &&
                  ready.isEmpty &&
                  working.isEmpty &&
                  cancelled.isEmpty &&
                  !_feed.failed)
                SliverToBoxAdapter(
                  child: ListingMessage(
                    _feed.hasAssignments == false
                        ? labels.noAssignedProcesses
                        : _feed.search.isNotEmpty
                        ? labels.noProcessManagerLotsMatch
                        : _feed.filter == ManagerLotFilter.readyToDispatch
                        ? labels.noLotsReadyToDispatch
                        : labels.noProcessManagerLotsInFilter,
                  ),
                ),
              if (_feed.loading &&
                  !_feed.searching &&
                  _feed.items.isEmpty &&
                  !_feed.backgroundRefresh)
                InitialListLoader(label: labels.loadingIncomingLots),
              SliverPadding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppTheme.listHorizontalPadding,
                ),
                sliver: SliverList.builder(
                  itemCount: lots.length,
                  itemBuilder: (context, index) => IncomingLotCard(
                    lot: lots[index],
                    details: details[lots[index].lotId],
                    locationType: locations[lots[index].lotId],
                    locationName: locationNames[lots[index].lotId],
                    receiving: _receivingVisitId == lots[index].visitId,
                    onReceive: _busy ? null : () => _receive(lots[index]),
                  ),
                ),
              ),
              if (working.isNotEmpty)
                SliverPadding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppTheme.listHorizontalPadding,
                  ),
                  sliver: SliverList.builder(
                    itemCount: working.length,
                    itemBuilder: (context, index) => ProcessManagerWorkCard(
                      enableLotPause: widget.enableLotPause,
                      item: working[index],
                      key: ValueKey(working[index].visitId),
                      repository: widget.repository.workRepository,
                      service: widget.service,
                      enabled: !_busy,
                      revision: _feed.revision,
                      placementScan: _placementScans[working[index].visitId],
                      onPlacementScanUsed: () =>
                          _placementScans.remove(working[index].visitId),
                      onChanged: () => _feed.load(reset: true),
                      onBusyChanged: (busy) {
                        if (mounted) setState(() => _processingWork = busy);
                      },
                      onRetrieve:
                          _busy ||
                              working[index].locationType != 'STORAGE' ||
                              working[index].locationId == null
                          ? null
                          : () => _retrieve(working[index]),
                    ),
                  ),
                ),
              if (ready.isNotEmpty) ...[
                SliverPadding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppTheme.listHorizontalPadding,
                  ),
                  sliver: SliverList.builder(
                    itemCount: ready.length,
                    itemBuilder: (context, index) => ProcessManagerDispatchCard(
                      item: ready[index],
                      dispatching:
                          _dispatch.dispatchingLotId == ready[index].lotId,
                      onLink: _busy ? null : () => _linkTrolley(ready[index]),
                      onDispatch: _busy
                          ? null
                          : () => _dispatchLot(ready[index]),
                    ),
                  ),
                ),
              ],
              if (cancelled.isNotEmpty)
                SliverPadding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppTheme.listHorizontalPadding,
                  ),
                  sliver: SliverList.builder(
                    itemCount: cancelled.length,
                    itemBuilder: (context, index) {
                      final item = cancelled[index];
                      return CancelledLotCard(
                        key: ValueKey('cancelled-${item.lotId}'),
                        number: item.lotNumber!,
                        styleNumber: item.styleNumber,
                        quantity: item.quantity,
                        quantityUnit: item.quantityUnit,
                        locationType: item.locationType,
                        locationName:
                            item.locationName ??
                            (item.locationType == 'PROCESS_AREA'
                                ? item.stationName
                                : null),
                        reason: item.cancellationReason,
                      );
                    },
                  ),
                ),
              if (_feed.failed && _feed.items.isNotEmpty)
                SliverToBoxAdapter(
                  child: ListingPaginationFooter(
                    error: labels.incomingLotsFailed,
                    onRetry: _feed.loading || _busy ? null : _feed.retry,
                  ),
                ),
              if (_feed.loading &&
                  !_feed.refreshing &&
                  !_feed.backgroundRefresh)
                const SliverToBoxAdapter(
                  child: ListingPaginationFooter(loading: true, onRetry: null),
                ),
              const SliverToBoxAdapter(
                child: SizedBox(height: AppTheme.listBottomSpacing),
              ),
            ],
          ),
        ),
      );
    },
  );
}
