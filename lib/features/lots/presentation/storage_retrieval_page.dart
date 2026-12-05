import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../app/widgets/workspace_scaffold.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../nfc/domain/nfc_service.dart';
import '../../nfc/presentation/nfc_sheet_route.dart';
import '../../nfc/presentation/scan_processing.dart';
import '../../nfc/presentation/scan_sheet.dart';
import '../data/storage_retrieval_repository.dart';
import 'storage_messages.dart';

class StorageRetrievalPage extends StatefulWidget {
  const StorageRetrievalPage({
    required this.repository,
    required this.service,
    required this.onBack,
    required this.onLogout,
    super.key,
  });

  final StorageRetrievalRepository repository;
  final NfcService service;
  final VoidCallback onBack;
  final VoidCallback onLogout;

  @override
  State<StorageRetrievalPage> createState() => _StorageRetrievalPageState();
}

class _StorageRetrievalPageState extends State<StorageRetrievalPage> {
  bool _busy = false;
  StoredLot? _lot;
  ModalBottomSheetRoute<bool>? _scanRoute;

  Future<bool> _scan(
    String title,
    Future<void> Function(String uid) action,
  ) async {
    final route = nfcSheetRoute<bool>(
      builder: (sheetContext) => ScanSheet(
        service: widget.service,
        title: title,
        autoStart: true,
        processResult: (scan) async {
          final labels = AppLocalizations.of(sheetContext);
          try {
            await action(scan.identifier);
          } on Exception catch (error) {
            throw ScanProcessingFailure(
              storageFailureMessage(
                error,
                labels,
                fallback: labels.storageRetrieveFailed,
              ),
            );
          }
          if (sheetContext.mounted) Navigator.pop(sheetContext, true);
          return labels.storageScanConfirmed;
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

  Future<void> _retrieve() async {
    if (_busy) return;
    final labels = AppLocalizations.of(context);
    setState(() {
      _busy = true;
      _lot = null;
    });
    try {
      final unitScanned = await _scan(labels.storageScanUnit, (uid) async {
        final lot = await widget.repository.findStoredLot(uid);
        if (mounted) setState(() => _lot = lot);
      });
      if (!mounted || !unitScanned) return;
      final lot = _lot;
      if (lot == null) return;
      final retrieved = await _scan(
        labels.storageScanTrolley,
        (uid) => widget.repository.retrieve(lot, uid),
      );
      if (!mounted || !retrieved) return;
      setState(() => _lot = null);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(labels.storageRetrieved(lot.lotNumber, lot.unitCode)),
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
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
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final labels = AppLocalizations.of(context);
    final lot = _lot;
    return WorkspaceScaffold(
      onLogout: widget.onLogout,
      onBack: () {
        if (!_busy) widget.onBack();
      },
      backLabel: labels.storageBackToReceiving,
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            labels.storageRetrieveTitle,
            style: Theme.of(
              context,
            ).textTheme.headlineSmall?.copyWith(color: Colors.white),
          ),
          const SizedBox(height: 12),
          Text(
            labels.storageRetrieveHelp,
            style: const TextStyle(color: Colors.white),
          ),
          if (lot != null) ...[
            const SizedBox(height: 16),
            Card(
              child: ListTile(
                title: Text(lot.lotNumber),
                subtitle: Text(labels.storageUnitLocation(lot.unitCode)),
              ),
            ),
          ],
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _busy ? null : _retrieve,
            icon: const Icon(Icons.nfc),
            label: Text(labels.storageRetrieveAction),
          ),
          if (_busy) const LinearProgressIndicator(),
        ],
      ),
    );
  }
}
