import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../../../../app/app_theme.dart';
import '../../../../app/formatters/status_label.dart';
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
import 'process_quality_form.dart';
import 'lot_location_field.dart';
import 'notification_lot_metadata.dart';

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
  final PlacementScan? placementScan;
  final VoidCallback? onPlacementScanUsed;
  @override
  State<ProcessManagerWorkCard> createState() => _ProcessManagerWorkCardState();
}

class _ProcessManagerWorkCardState extends State<ProcessManagerWorkCard> {
  late final LotWorkController controller;
  ModalBottomSheetRoute<bool>? _scanRoute;
  bool _placementScanUsed = false;
  @override
  void initState() {
    super.initState();
    controller = LotWorkController(
      widget.repository,
      widget.item.visitId!,
      initialItems: widget.item.processes,
    );
  }

  @override
  void didUpdateWidget(covariant ProcessManagerWorkCard oldWidget) {
    super.didUpdateWidget(oldWidget);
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
    controller.dispose();
    super.dispose();
  }

  Future<bool> _perform(
    ProcessExecution process,
    String action,
    Map<String, Object?> body,
  ) async {
    if (controller.busy) return false;
    final onBusyChanged = widget.onBusyChanged;
    onBusyChanged(true);
    bool success;
    try {
      success = await controller.perform(process.id, action, body);
    } finally {
      onBusyChanged(false);
    }
    if (mounted && success) await widget.onChanged();
    return success;
  }

  Future<void> _start(ProcessExecution process) async {
    if (!widget.enabled || controller.busy || _scanRoute != null) return;
    final previousScan = _placementScanUsed
        ? null
        : widget.placementScan?.startRequest(
            visit: widget.item.visitId!,
            execution: process.id,
            nfcMode: process.nfcMode,
          );
    if (previousScan != null) {
      _placementScanUsed = true;
      widget.onPlacementScanUsed?.call();
      await _perform(process, 'start', previousScan);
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

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final labels = AppLocalizations.of(context);
      final text = Theme.of(context).textTheme;
      final enabled = widget.enabled && !controller.busy;
      final locationName = widget.item.locationType == 'PROCESS_AREA'
          ? controller.currentProcessName ?? widget.item.locationName
          : widget.item.locationName;
      return LotCardFrame(
        number: widget.item.lotNumber!,
        children: [
          if (widget.item.styleNumber case final style?
              when style.isNotEmpty) ...[
            Text(labels.incomingStyleLabel(style), style: text.bodyMedium),
            const SizedBox(height: 4),
          ],
          Text(
            labels.statusLabel(statusLabel(widget.item.lotStatus, labels)),
            style: text.bodyMedium,
          ),
          NotificationLotMetadata(item: widget.item),
          const SizedBox(height: 12),
          LotLocationField(
            locationType: widget.item.locationType,
            locationName: locationName,
          ),
          const SizedBox(height: 12),
          if (widget.item.lotStatus == 'IN_STORAGE')
            FilledButton.icon(
              style: AppTheme.navyButtonStyle,
              onPressed: widget.onRetrieve,
              icon: const Icon(Icons.nfc),
              label: Text(labels.retrieveToTrolley),
            )
          else ...[
            if (controller.busy) const LinearProgressIndicator(),
            if (controller.failed) ...[
              Text(
                controller.errorMessage ?? labels.processActionFailed,
                style: const TextStyle(color: Color(0xFFB91C1C)),
              ),
              TextButton(
                onPressed: enabled ? controller.load : null,
                child: Text(labels.retry),
              ),
            ],
            if (!controller.busy &&
                !controller.failed &&
                controller.items.isEmpty)
              Text(labels.noLotProcesses, style: text.bodyMedium),
            for (final process in controller.items) ...[
              const SizedBox(height: 8),
              if (controller.items.length > 1 || process.name != locationName)
                Text(process.name, style: text.titleSmall),
              Text(
                labels.statusLabel(statusLabel(process.status, labels)),
                style: text.bodySmall,
              ),
              const SizedBox(height: 8),
              if (process.status == 'PENDING')
                FilledButton.icon(
                  style: AppTheme.navyButtonStyle,
                  onPressed: enabled ? () => _start(process) : null,
                  icon: const Icon(Icons.play_arrow),
                  label: Text(labels.startProcess),
                ),
              if (process.status == 'PAUSED' || process.status == 'BLOCKED')
                FilledButton.icon(
                  style: AppTheme.navyButtonStyle,
                  onPressed: enabled
                      ? () => _perform(
                          process,
                          process.status == 'PAUSED' ? 'resume' : 'unblock',
                          {},
                        )
                      : null,
                  icon: Icon(
                    process.status == 'PAUSED'
                        ? Icons.play_arrow
                        : Icons.lock_open,
                  ),
                  label: Text(
                    process.status == 'PAUSED'
                        ? labels.resumeProcess
                        : labels.unblockProcess,
                  ),
                ),
              if (process.status == 'IN_PROGRESS')
                if (process.quality) ...[
                  FilledButton.icon(
                    style: AppTheme.pauseButtonStyle,
                    onPressed: enabled
                        ? () => _perform(process, 'pause', {})
                        : null,
                    icon: const Icon(Icons.pause),
                    label: Text(labels.pauseProcess),
                  ),
                  const SizedBox(height: 8),
                  ProcessQualityForm(
                    key: ValueKey(process.id),
                    busy: !enabled,
                    onComplete: (body) => _perform(process, 'complete', body),
                  ),
                ] else
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          style: AppTheme.pauseButtonStyle,
                          onPressed: enabled
                              ? () => _perform(process, 'pause', {})
                              : null,
                          icon: const Icon(Icons.pause),
                          label: Text(labels.pauseProcess),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: FilledButton.icon(
                          style: AppTheme.dispatchButtonStyle,
                          onPressed: enabled
                              ? () => _perform(process, 'complete', {})
                              : null,
                          icon: const Icon(Icons.check_circle_outline),
                          label: Text(labels.completeProcess),
                        ),
                      ),
                    ],
                  ),
            ],
          ],
        ],
      );
    },
  );
}
