import 'widgets/scan_feedback_banner.dart';
import 'widgets/scanner_target.dart';
import 'scan_processing.dart';

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../app/app_theme.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../domain/nfc_service.dart';
import 'scan_controller.dart';
import 'scan_messages.dart';

class ScanSheet extends StatefulWidget {
  const ScanSheet({
    required this.service,
    this.processResult,
    this.title,
    this.processingLabel,
    this.autoStart = false,
    super.key,
  });

  final NfcService service;
  final ScanResultProcessor? processResult;
  final String? title;
  final String? processingLabel;
  final bool autoStart;

  @override
  State<ScanSheet> createState() => _ScanSheetState();
}

class _ScanSheetState extends State<ScanSheet> with WidgetsBindingObserver {
  late final ScanController controller;

  @override
  void initState() {
    super.initState();
    controller = ScanController(
      widget.service,
      processResult: widget.processResult,
    );
    WidgetsBinding.instance.addObserver(this);
    unawaited(_initialize());
  }

  Future<void> _initialize() async {
    await controller.refresh();
    if (mounted && widget.autoStart && controller.status == NfcStatus.enabled) {
      await controller.scan(
        readerMessage: AppLocalizations.of(context).readerPrompt,
      );
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      unawaited(controller.cancel());
    } else if (state == AppLifecycleState.resumed) {
      unawaited(controller.refresh());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return FractionallySizedBox(
      heightFactor: 0.85,
      child: Material(
        color: AppColors.background,
        child: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [AppColors.background, Color(0xFF092654)],
            ),
          ),
          child: SafeArea(
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: ListenableBuilder(
                  listenable: controller,
                  builder: (context, _) {
                    final ready = controller.status == NfcStatus.enabled;

                    final statusColor = controller.busy
                        ? AppColors.primary
                        : ready
                        ? const Color(0xFF147D59)
                        : const Color(0xFF8A5310);
                    final statusLabel = controller.processing
                        ? (widget.processingLabel ?? strings.processingTag)
                        : controller.busy
                        ? strings.nfcScanningStatus
                        : switch (controller.status) {
                            NfcStatus.enabled => strings.nfcReadyStatus,
                            NfcStatus.disabled => strings.nfcOffStatus,
                            NfcStatus.unsupported =>
                              strings.nfcUnavailableStatus,
                            null => strings.nfcCheckingStatus,
                          };
                    return PopScope(
                      canPop: !controller.processing,
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Text(
                                    widget.title ?? strings.scanTitle,
                                    style: theme.textTheme.headlineSmall
                                        ?.copyWith(color: AppColors.paper),
                                  ),
                                ),
                                IconButton(
                                  tooltip: AppLocalizations.of(
                                    context,
                                  ).closeScanner,
                                  color: AppColors.paper,
                                  onPressed: controller.processing
                                      ? null
                                      : () => Navigator.maybePop(context),
                                  icon: const Icon(Icons.close),
                                ),
                              ],
                            ),
                            const SizedBox(height: 24),
                            Card(
                              shape: const RoundedRectangleBorder(
                                borderRadius: AppTheme.cardRadius,
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(24),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Center(
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                          vertical: 8,
                                        ),
                                        decoration: BoxDecoration(
                                          color: statusColor.withValues(
                                            alpha: 0.08,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            24,
                                          ),
                                        ),
                                        child: Text(
                                          statusLabel,
                                          textAlign: TextAlign.center,
                                          style: theme.textTheme.labelLarge
                                              ?.copyWith(color: statusColor),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 24),
                                    ScannerTarget(
                                      busy: controller.busy,
                                      ready: ready,
                                    ),
                                    const SizedBox(height: 24),
                                    Text(
                                      controller.processing
                                          ? (widget.processingLabel ??
                                                strings.processingTag)
                                          : controller.busy
                                          ? strings.scanInProgress
                                          : switch (controller.status) {
                                              NfcStatus.enabled =>
                                                strings.nfcReady,
                                              NfcStatus.disabled =>
                                                strings.nfcDisabled,
                                              NfcStatus.unsupported =>
                                                strings.nfcUnsupported,
                                              null => strings.nfcCheckPrompt,
                                            },
                                      textAlign: TextAlign.center,
                                      style: theme.textTheme.bodyLarge
                                          ?.copyWith(height: 1.5),
                                    ),
                                    const SizedBox(height: 24),
                                    if (controller.processing)
                                      FilledButton.icon(
                                        onPressed: null,
                                        icon: const SizedBox.square(
                                          dimension: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        ),
                                        label: Text(
                                          (widget.processingLabel ??
                                              strings.processingTag),
                                        ),
                                      )
                                    else if (controller.busy)
                                      OutlinedButton.icon(
                                        onPressed: controller.cancel,
                                        icon: const Icon(Icons.close),
                                        label: Text(strings.cancelScan),
                                      )
                                    else
                                      FilledButton.icon(
                                        onPressed: ready
                                            ? () => controller.scan(
                                                readerMessage:
                                                    strings.readerPrompt,
                                              )
                                            : null,
                                        icon: const Icon(Icons.nfc),
                                        label: Text(strings.scanTag),
                                      ),
                                    if (controller.message
                                        case final message?) ...[
                                      const SizedBox(height: 16),
                                      ScanFeedbackBanner(
                                        message: message,
                                        text:
                                            controller.feedback ??
                                            message.localize(strings),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Icon(
                                  Icons.info_outline,
                                  size: 20,
                                  color: Color(0xFFB5C7E6),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    strings.scanPlacementHint,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: const Color(0xFFB5C7E6),
                                      height: 1.5,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
