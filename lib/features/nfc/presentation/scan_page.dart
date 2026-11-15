import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart' hide TextDirection;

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
    final dateFormat = DateFormat.yMMMd(strings.localeName).add_jm();
    return Scaffold(
      appBar: AppBar(
        title: Text(strings.appTitle),
        actions: [?widget.accountMenu],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListenableBuilder(
              listenable: controller,
              builder: (context, _) => SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Image.asset(
                      'assets/branding/logo.png',
                      height: 108,
                      fit: BoxFit.contain,
                      excludeFromSemantics: true,
                    ),
                    const SizedBox(height: 24),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Icon(
                              Icons.nfc,
                              size: 80,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                            const SizedBox(height: 24),
                            Text(
                              strings.scanTitle,
                              style: Theme.of(context).textTheme.headlineSmall,
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              switch (controller.status) {
                                NfcStatus.enabled => strings.nfcReady,
                                NfcStatus.disabled => strings.nfcDisabled,
                                NfcStatus.unsupported => strings.nfcUnsupported,
                                null => strings.nfcCheckPrompt,
                              },
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            const SizedBox(height: 24),
                            if (controller.busy) ...[
                              const LinearProgressIndicator(),
                              const SizedBox(height: 16),
                              Text(
                                strings.scanInProgress,
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 16),
                              OutlinedButton(
                                onPressed: controller.cancel,
                                child: Text(strings.cancelScan),
                              ),
                            ] else ...[
                              FilledButton.icon(
                                onPressed:
                                    controller.status == NfcStatus.enabled
                                    ? () => controller.scan(
                                        readerMessage: strings.readerPrompt,
                                      )
                                    : null,
                                icon: const Icon(Icons.nfc),
                                label: Text(strings.scanTag),
                              ),
                              TextButton(
                                onPressed: controller.refresh,
                                child: Text(strings.checkAvailability),
                              ),
                            ],
                            if (controller.message case final message?) ...[
                              const SizedBox(height: 16),
                              Semantics(
                                liveRegion: true,
                                child: Text(
                                  message.localize(strings),
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            ],
                            if (controller.result case final result?) ...[
                              const SizedBox(height: 24),
                              Card(
                                child: Padding(
                                  padding: const EdgeInsets.all(20),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(strings.tagIdentifier),
                                      SelectableText(
                                        result.identifier,
                                        textDirection: TextDirection.ltr,
                                        style: Theme.of(
                                          context,
                                        ).textTheme.titleLarge,
                                      ),
                                      const SizedBox(height: 12),
                                      Text(
                                        strings.scannedAt(
                                          dateFormat.format(
                                            result.scannedAt.toLocal(),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
