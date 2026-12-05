import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../app/widgets/workspace_scaffold.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../nfc/domain/nfc_service.dart';
import '../../nfc/presentation/nfc_sheet_route.dart';
import '../../nfc/presentation/scan_processing.dart';
import '../../nfc/presentation/scan_sheet.dart';
import '../data/lot_receiving_repository.dart';
import '../data/storage_retrieval_repository.dart';
import 'storage_messages.dart';
import 'storage_retrieval_page.dart';

class LotReceivingPage extends StatefulWidget {
  const LotReceivingPage({
    required this.repository,
    required this.storageRepository,
    required this.service,
    required this.onLogout,
    super.key,
  });

  final LotReceivingRepository repository;
  final StorageRetrievalRepository storageRepository;
  final NfcService service;
  final VoidCallback onLogout;

  @override
  State<LotReceivingPage> createState() => _LotReceivingPageState();
}

class _LotReceivingPageState extends State<LotReceivingPage> {
  final _lots = <String, IncomingLot>{};
  final _received = <String>{};
  int _page = 0;
  int _loaded = 0;
  bool _hasMore = false;
  bool _loading = false;
  bool _loadFailed = false;
  bool _receiving = false;
  bool _storageOpen = false;
  ModalBottomSheetRoute<bool>? _scanRoute;

  @override
  void initState() {
    super.initState();
    unawaited(_load(reset: true));
  }

  Future<void> _load({bool reset = false}) async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _loadFailed = false;
    });
    try {
      final batch = await widget.repository.notifications(reset ? 0 : _page);
      if (!mounted) return;
      setState(() {
        if (reset) {
          _lots.clear();
          _loaded = 0;
          _page = 0;
        }
        for (final lot in batch.items.nonNulls) {
          if (!_received.contains(lot.visitId)) _lots[lot.visitId] = lot;
        }
        _loaded += batch.items.length;
        _page++;
        _hasMore = batch.items.isNotEmpty && _loaded < batch.total;
      });
    } on Exception {
      if (mounted) setState(() => _loadFailed = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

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
                fallback: labels.receiveFailed,
              ),
            );
          }
          if (sheetContext.mounted) Navigator.pop(sheetContext, true);
          return labels.receiveSucceeded;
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
    if (_receiving) return;
    final labels = AppLocalizations.of(context);
    setState(() => _receiving = true);
    try {
      final verified = await _scan(
        labels.receiveScanTrolley,
        (uid) => widget.repository.verifyTrolley(lot, uid),
      );
      if (!mounted || !verified) return;
      final received = await _scan(
        labels.receiveScanDestination,
        (uid) => widget.repository.receive(lot, uid),
      );
      if (!mounted || !received) return;
      setState(() {
        _received.add(lot.visitId);
        _lots.remove(lot.visitId);
      });
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(labels.receiveSucceeded)));
    } finally {
      if (mounted) setState(() => _receiving = false);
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
    if (_storageOpen) {
      return PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) setState(() => _storageOpen = false);
        },
        child: StorageRetrievalPage(
          repository: widget.storageRepository,
          service: widget.service,
          onLogout: widget.onLogout,
          onBack: () => setState(() => _storageOpen = false),
        ),
      );
    }
    return WorkspaceScaffold(
      onLogout: widget.onLogout,
      body: RefreshIndicator(
        onRefresh: () => _load(reset: true),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              labels.incomingLotsTitle,
              style: Theme.of(
                context,
              ).textTheme.headlineSmall?.copyWith(color: Colors.white),
            ),
            OutlinedButton.icon(
              onPressed: _receiving
                  ? null
                  : () => setState(() => _storageOpen = true),
              icon: const Icon(Icons.inventory_2_outlined),
              label: Text(labels.storageRetrieveTitle),
            ),
            for (final lot in _lots.values)
              Card(
                child: ListTile(
                  title: Text(lot.number),
                  subtitle: Text(lot.station),
                  trailing: FilledButton(
                    onPressed: _receiving ? null : () => _receive(lot),
                    child: Text(labels.receiveAccept),
                  ),
                ),
              ),
            if (_loading) const LinearProgressIndicator(),
            if (_loadFailed || (!_loading && _lots.isEmpty))
              Text(
                _loadFailed
                    ? labels.incomingLotsFailed
                    : labels.incomingLotsEmpty,
                style: const TextStyle(color: Colors.white),
              ),
            if (!_loading && _hasMore)
              TextButton(
                onPressed: _load,
                child: Text(labels.incomingLotsMore),
              ),
            OutlinedButton(
              onPressed: _loading ? null : () => _load(reset: true),
              child: Text(labels.incomingLotsRefresh),
            ),
          ],
        ),
      ),
    );
  }
}
