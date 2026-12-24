import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../../../../app/app_theme.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../notifications/domain/app_notification.dart';
import '../../../nfc/domain/nfc_service.dart';
import '../../../nfc/presentation/nfc_sheet_route.dart';
import '../../../nfc/presentation/scan_sheet.dart';
import '../../../nfc/presentation/scan_processing.dart';
import '../../data/lot_work_repository.dart';
import '../../domain/process_execution.dart';
import '../../domain/placement_scan.dart';
import '../lot_work_controller.dart';
import 'lot_card_frame.dart';
import 'process_quality_sheet.dart';
import 'lot_card_stage.dart';

class ProcessManagerWorkCard extends StatefulWidget {
  const ProcessManagerWorkCard({
    required this.item,
    required this.repository,
    required this.service,
    required this.onRetrieve,
    required this.onChanged,
    required this.onBusyChanged,
    required this.revision,
    required this.enabled,
    this.enableLotPause = false,
    this.placementScan,
    this.onPlacementScanUsed,
    super.key,
  });
  final AppNotification item;
  final LotWorkRepository repository;
  final NfcService service;
  final VoidCallback? onRetrieve;
  final Future<void> Function() onChanged;
  final ValueChanged<bool> onBusyChanged;
  final int revision;
  final bool enabled;
  final bool enableLotPause;

  final PlacementScan? placementScan;
  final VoidCallback? onPlacementScanUsed;
  @override
  State<ProcessManagerWorkCard> createState() => _ProcessManagerWorkCardState();
}

class _ProcessManagerWorkCardState extends State<ProcessManagerWorkCard> {
  late final LotWorkController controller;
  ModalBottomSheetRoute<bool>? _scanRoute;
  bool _placementScanUsed = false;
  ProcessExecution? _failedStart;
  ModalBottomSheetRoute<bool>? _qualityRoute;
  PlacementScan? _machinePlacement;
  @override
  void initState() {
    super.initState();
    _machinePlacement = widget.placementScan;
    controller = LotWorkController(
      widget.repository,
      widget.item.visitId!,
      initialItems: widget.item.processes,
    );
  }

  @override
  void didUpdateWidget(covariant ProcessManagerWorkCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Refreshing notifications must not replay older placement evidence over a
    // machine resolved by a later Start scan.
    if (widget.placementScan != null &&
        widget.placementScan != oldWidget.placementScan) {
      _placementScanUsed = false;
      _failedStart = null;
      _machinePlacement = widget.placementScan;
    }
    if (widget.item.locationType != 'PROCESS_AREA') {
      _machinePlacement = null;
    }
    if (oldWidget.revision != widget.revision &&
        widget.item.lotStatus != 'IN_STORAGE') {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !controller.busy) {
          controller.replaceProcesses(widget.item.processes);
        }
      });
    }
  }

  @override
  void dispose() {
    final route = _scanRoute;
    if (route != null && route.isActive) {
      scheduleMicrotask(() {
        if (route.isActive) route.navigator?.removeRoute(route);
      });
    }
    final quality = _qualityRoute;
    if (quality != null && quality.isActive) {
      scheduleMicrotask(() {
        if (quality.isActive) quality.navigator?.removeRoute(quality);
      });
    }
    controller.dispose();
    super.dispose();
  }

  Future<bool> _perform(
    ProcessExecution process,
    String action,
    Map<String, Object?> body, {
    VoidCallback? onSuccess,
  }) async {
    if (controller.busy) return false;
    _failedStart = null;
    final onBusyChanged = widget.onBusyChanged;
    onBusyChanged(true);
    bool success;
    try {
      success = await controller.perform(process.id, action, body);
      if (!success && action == 'start') _failedStart = process;
      if (success) onSuccess?.call();
    } finally {
      onBusyChanged(false);
    }
    if (mounted && success) await widget.onChanged();
    return success;
  }

  Future<void> _start(ProcessExecution process, {bool rescan = false}) async {
    if (!widget.enabled || controller.busy || _scanRoute != null) return;
    if (rescan) {
      // An explicit rescan replaces rejected placement evidence. Ordinary retry
      // still reuses the Accept scan, including after a transport failure.
      _placementScanUsed = true;
      widget.onPlacementScanUsed?.call();
    }
    final previousScan = _placementScanUsed
        ? null
        : widget.placementScan?.startRequest(
            visit: widget.item.visitId!,
            execution: process.id,
            nfcMode: process.nfcMode,
          );
    if (previousScan != null) {
      final onUsed = widget.onPlacementScanUsed;
      await _perform(
        process,
        'start',
        previousScan,
        onSuccess: () {
          _placementScanUsed = true;
          onUsed?.call();
        },
      );
      return;
    }
    final onBusyChanged = widget.onBusyChanged;
    onBusyChanged(true);
    final route = nfcSheetRoute<bool>(
      builder: (scanContext) => ScanSheet(
        service: widget.service,
        autoStart: true,
        title: process.nfcMode == 'PROCESS'
            ? AppLocalizations.of(scanContext).scanProcessToStart
            : AppLocalizations.of(scanContext).scanMachineToStart,
        processResult: (scan) async {
          final labels = AppLocalizations.of(scanContext);
          final machine = process.nfcMode == 'DEVICES'
              ? await widget.repository.resolveTag(scan.identifier)
              : null;
          final success = await controller.perform(
            process.id,
            'start',
            process.nfcMode == 'PROCESS'
                ? {'processNfcUid': scan.identifier}
                : {
                    'machineNfcUids': [scan.identifier],
                  },
          );
          if (!success) {
            throw ScanProcessingFailure(
              controller.errorMessage ?? labels.processActionFailed,
            );
          }
          if (mounted && machine?.assetType == 'MACHINE') {
            setState(() {
              _machinePlacement = PlacementScan(
                lotId: widget.item.lotId!,
                visitId: widget.item.visitId!,
                executionId: process.id,
                assetType: 'MACHINE',
                uid: scan.identifier,
                machineName: machine!.machineName,
              );
            });
          }
          if (scanContext.mounted) Navigator.pop(scanContext, true);
          return '';
        },
      ),
    );
    _scanRoute = route;
    bool? started;
    try {
      started = await Navigator.of(context).push(route);
      await route.completed;
    } finally {
      _scanRoute = null;
      onBusyChanged(false);
    }
    if (mounted && started == true) await widget.onChanged();
  }

  Future<void> _completeQuality(ProcessExecution process) async {
    if (!widget.enabled || controller.busy || _qualityRoute != null) return;
    final route = ModalBottomSheetRoute<bool>(
      builder: (_) => ProcessQualitySheet(
        quantityUnit: widget.item.quantityUnit,
        onComplete: (body) => _perform(process, 'complete', body),
        errorMessage: () => controller.errorMessage,
      ),
      isScrollControlled: true,
      backgroundColor: AppColors.background,
      useSafeArea: true,
      showDragHandle: true,
      isDismissible: false,
      enableDrag: false,
    );
    _qualityRoute = route;
    try {
      await Navigator.of(context).push(route);
      await route.completed;
    } finally {
      _qualityRoute = null;
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final labels = AppLocalizations.of(context);
      final text = Theme.of(context).textTheme;
      final enabled = widget.enabled && !controller.busy;
      final placement = _machinePlacement;
      final placedMachine =
          placement != null &&
              placement.assetType == 'MACHINE' &&
              placement.visitId == widget.item.visitId &&
              controller.items.any(
                (process) =>
                    process.id == placement.executionId && !process.finished,
              )
          ? placement.machineName
          : null;
      final locationName = widget.item.locationType == 'PROCESS_AREA'
          ? widget.item.currentMachineName ??
                placedMachine ??
                widget.item.locationName ??
                controller.currentProcessName
          : widget.item.locationName;
      final pending = controller.items
          .where((process) => !process.finished)
          .toList();
      final stage = widget.item.lotStatus == 'IN_STORAGE'
          ? LotCardStage.storage
          : pending.any((process) => process.status == 'IN_PROGRESS')
          ? LotCardStage.running
          : pending.any((process) => process.status == 'PAUSED')
          ? LotCardStage.paused
          : pending.any((process) => process.status == 'BLOCKED')
          ? LotCardStage.blocked
          : LotCardStage.ready;
      Widget button(
        String label,
        IconData icon,
        Color color,
        VoidCallback? onPressed, {
        Color foreground = AppColors.paper,
      }) => FilledButton.icon(
        style: lotActionStyle(color, foreground: foreground),
        onPressed: onPressed,
        icon: Icon(icon, size: 18),
        label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
      );
      Widget processActions(ProcessExecution process) {
        switch (process.status) {
          case 'PENDING':
            return button(
              labels.startProcess,
              Icons.play_arrow,
              LotCardStage.ready.color,
              enabled ? () => _start(process) : null,
            );
          case 'PAUSED':
            return button(
              labels.resumeProcess,
              Icons.play_arrow,
              const Color(0xFF9333EA),
              enabled ? () => _perform(process, 'resume', {}) : null,
            );
          case 'BLOCKED':
            return button(
              labels.unblockProcess,
              Icons.lock_open,
              LotCardStage.incoming.color,
              enabled ? () => _perform(process, 'unblock', {}) : null,
            );
          case 'IN_PROGRESS':
            return Row(
              children: [
                if (widget.enableLotPause) ...[
                  Expanded(
                    child: button(
                      labels.pauseProcess,
                      Icons.pause,
                      LotCardStage.paused.color,
                      enabled ? () => _perform(process, 'pause', {}) : null,
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: button(
                    labels.completeProcess,
                    Icons.check_circle_outline,
                    AppColors.dispatchBackground,
                    enabled
                        ? () => process.quality
                              ? _completeQuality(process)
                              : _perform(process, 'complete', {})
                        : null,
                  ),
                ),
              ],
            );
          default:
            return const SizedBox();
        }
      }

      final Widget actions;
      final rejectedStart = _failedStart;
      if (controller.failed &&
          rejectedStart != null &&
          pending.any(
            (process) =>
                process.id == rejectedStart.id && process.status == 'PENDING',
          )) {
        actions = Row(
          children: [
            Expanded(
              child: button(
                labels.retry,
                Icons.refresh,
                AppColors.secondaryActionBackground,
                enabled ? () => _start(rejectedStart) : null,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: button(
                labels.scanAgain,
                Icons.nfc,
                AppColors.secondaryActionBackground,
                enabled ? () => _start(rejectedStart, rescan: true) : null,
              ),
            ),
          ],
        );
      } else if (controller.failed) {
        actions = button(
          labels.retry,
          Icons.refresh,
          AppColors.secondaryActionBackground,
          enabled ? controller.load : null,
        );
      } else if (widget.item.lotStatus == 'IN_STORAGE') {
        actions = button(
          labels.retrieveToTrolley,
          Icons.nfc,
          AppColors.secondaryActionBackground,
          widget.onRetrieve,
        );
      } else if (pending.length == 1) {
        actions = processActions(pending.single);
      } else if (pending.isEmpty) {
        actions = Center(
          child: Text(labels.noLotProcesses, style: text.bodySmall),
        );
      } else {
        actions = LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final process in pending)
                  SizedBox(
                    width: constraints.maxWidth,
                    child: Row(
                      children: [
                        SizedBox(
                          width: 70,
                          child: Text(
                            process.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: text.labelSmall,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(child: processActions(process)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        );
      }
      return LotCardFrame(
        number: widget.item.lotNumber!,
        styleNumber: widget.item.styleNumber,
        quantity: widget.item.quantity,
        quantityUnit: widget.item.quantityUnit,
        stage: stage,
        processingExecution: widget.item.processingTimeExecution,
        currentProcess:
            widget.item.currentProcess.name ?? controller.currentProcessName,
        nextProcess: widget.item.nextProcess.name,
        showNextProcess: widget.item.hasNextProcess,
        locationType: widget.item.locationType,
        locationName: locationName,
        actions: actions,
        feedback: controller.failed
            ? Tooltip(
                message: controller.errorMessage ?? labels.processActionFailed,
                child: Text(
                  controller.errorMessage ?? labels.processActionFailed,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: text.bodySmall?.copyWith(
                    color: const Color(0xFFB91C1C),
                  ),
                ),
              )
            : controller.busy
            ? const LinearProgressIndicator()
            : null,
      );
    },
  );
}
