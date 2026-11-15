import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart' hide TextDirection;

import '../../../app/app_theme.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../domain/nfc_service.dart';
import 'scan_controller.dart';
import 'scan_messages.dart';

class ScanPage extends StatefulWidget {
  const ScanPage({required this.service, this.accountMenu, super.key});

  final NfcService service;
  final Widget? accountMenu;

  @override
  State<ScanPage> createState() => _ScanPageState();
}

class _ScanPageState extends State<ScanPage> with WidgetsBindingObserver {
  late final ScanController controller;

  @override
  void initState() {
    super.initState();
    controller = ScanController(widget.service);
    WidgetsBinding.instance.addObserver(this);
    unawaited(controller.refresh());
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
    return Scaffold(
      body: DecoratedBox(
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
                  final result = controller.result;
                  final statusColor = controller.busy
                      ? AppColors.primary
                      : ready
                      ? const Color(0xFF147D59)
                      : const Color(0xFF8A5310);
                  final statusLabel = controller.busy
                      ? strings.nfcScanningStatus
                      : switch (controller.status) {
                          NfcStatus.enabled => strings.nfcReadyStatus,
                          NfcStatus.disabled => strings.nfcOffStatus,
                          NfcStatus.unsupported => strings.nfcUnavailableStatus,
                          null => strings.nfcCheckingStatus,
                        };
                  return SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Image.asset(
                              'assets/branding/logo.png',
                              width: 36,
                              height: 36,
                              fit: BoxFit.contain,
                              excludeFromSemantics: true,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                strings.appTitle,
                                style: theme.textTheme.titleLarge?.copyWith(
                                  color: Colors.white,
                                ),
                              ),
                            ),
                            if (widget.accountMenu case final menu?)
                              IconTheme(
                                data: const IconThemeData(color: Colors.white),
                                child: menu,
                              ),
                          ],
                        ),
                        const SizedBox(height: 24),
                        Text(
                          strings.scannerEyebrow,
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: const Color(0xFF9CB8EB),
                            letterSpacing: 2,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          strings.scanTitle,
                          style: theme.textTheme.headlineSmall?.copyWith(
                            color: Colors.white,
                            fontSize: 26,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 24),
                        Card(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(24),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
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
                                      borderRadius: BorderRadius.circular(24),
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
                                _ScannerTarget(
                                  busy: controller.busy,
                                  ready: ready,
                                ),
                                const SizedBox(height: 24),
                                Text(
                                  controller.busy
                                      ? strings.scanInProgress
                                      : switch (controller.status) {
                                          NfcStatus.enabled => strings.nfcReady,
                                          NfcStatus.disabled =>
                                            strings.nfcDisabled,
                                          NfcStatus.unsupported =>
                                            strings.nfcUnsupported,
                                          null => strings.nfcCheckPrompt,
                                        },
                                  textAlign: TextAlign.center,
                                  style: theme.textTheme.bodyLarge?.copyWith(
                                    height: 1.5,
                                  ),
                                ),
                                const SizedBox(height: 24),
                                if (controller.busy)
                                  OutlinedButton.icon(
                                    onPressed: controller.cancel,
                                    icon: const Icon(Icons.close),
                                    label: Text(strings.cancelScan),
                                  )
                                else
                                  FilledButton.icon(
                                    onPressed: ready
                                        ? () => controller.scan(
                                            readerMessage: strings.readerPrompt,
                                          )
                                        : null,
                                    icon: const Icon(Icons.nfc),
                                    label: Text(strings.scanTag),
                                  ),
                                if (!controller.busy)
                                  TextButton.icon(
                                    onPressed: controller.refresh,
                                    icon: const Icon(Icons.refresh, size: 20),
                                    label: Text(strings.checkAvailability),
                                  ),
                                if (controller.message case final message?) ...[
                                  const SizedBox(height: 16),
                                  Semantics(
                                    liveRegion: true,
                                    child: Container(
                                      padding: const EdgeInsets.all(14),
                                      decoration: BoxDecoration(
                                        color:
                                            (message == ScanMessage.succeeded
                                                    ? const Color(0xFF147D59)
                                                    : theme.colorScheme.error)
                                                .withValues(alpha: 0.06),
                                        borderRadius: AppTheme.radius,
                                      ),
                                      child: Text(
                                        message.localize(strings),
                                        textAlign: TextAlign.center,
                                      ),
                                    ),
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
                        const SizedBox(height: 28),
                        Text(
                          strings.latestScan,
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(22),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  result == null
                                      ? Icons.contactless_outlined
                                      : Icons.check_circle_outline,
                                  color: result == null
                                      ? AppColors.textSecondary
                                      : const Color(0xFF147D59),
                                  size: 28,
                                ),
                                const SizedBox(height: 14),
                                Text(
                                  result == null
                                      ? strings.noScansYet
                                      : strings.tagIdentifier,
                                  style: theme.textTheme.titleMedium,
                                ),
                                const SizedBox(height: 8),
                                if (result == null)
                                  Text(
                                    strings.noScansDescription,
                                    style: theme.textTheme.bodySmall,
                                  )
                                else ...[
                                  SelectableText(
                                    result.identifier,
                                    textDirection: TextDirection.ltr,
                                    style: theme.textTheme.titleLarge?.copyWith(
                                      color: AppColors.primary,
                                      letterSpacing: 1,
                                      height: 1.5,
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    strings.scannedAt(
                                      DateFormat.yMMMd(strings.localeName)
                                          .add_jm()
                                          .format(result.scannedAt.toLocal()),
                                    ),
                                    style: theme.textTheme.bodySmall,
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ScannerTarget extends StatelessWidget {
  const _ScannerTarget({required this.busy, required this.ready});

  final bool busy;
  final bool ready;

  @override
  Widget build(BuildContext context) => Center(
    child: SizedBox.square(
      dimension: 176,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: const Color(0xFFE0EAFE)),
              color: const Color(0xFFF6F9FF),
            ),
          ),
          if (busy)
            const Positioned.fill(
              child: CircularProgressIndicator(strokeWidth: 3),
            ),
          Container(
            width: 132,
            height: 132,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFFEAF1FF),
              border: Border.all(color: const Color(0xFFD6E4FF)),
            ),
            child: Icon(
              Icons.nfc,
              size: 68,
              color: ready ? AppColors.primary : AppColors.textSecondary,
            ),
          ),
        ],
      ),
    ),
  );
}
