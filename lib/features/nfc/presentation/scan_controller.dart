import 'dart:async';

import 'package:flutter/foundation.dart';

import '../domain/nfc_service.dart';

class ScanController extends ChangeNotifier {
  ScanController(this._service);

  final NfcService _service;
  NfcStatus? status;
  ScanResult? result;
  ScanMessage? message;
  bool busy = false;
  bool _disposed = false;
  bool _cancelRequested = false;

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  Future<void> refresh() async {
    if (busy) return;
    try {
      final availability = await _service.availability();
      if (_disposed || busy) return;
      status = availability;
      message = null;
    } on Exception {
      if (_disposed || busy) return;
      status = null;
      message = ScanMessage.availabilityFailed;
    }
    _changed();
  }

  Future<void> scan({required String readerMessage}) async {
    if (busy || _disposed) return;
    busy = true;
    _cancelRequested = false;
    result = null;
    message = null;
    _changed();
    try {
      status = await _service.availability();
      if (_disposed) return;
      if (_cancelRequested) throw const ScanCancelled();
      if (status != NfcStatus.enabled) return;
      result = await _service.scan(readerMessage: readerMessage);
      message = ScanMessage.succeeded;
    } on ScanCancelled {
      message = ScanMessage.cancelled;
    } on ScanFailure catch (error) {
      message = error.code;
    } on Exception {
      message = ScanMessage.failed;
    } finally {
      busy = false;
      _changed();
    }
  }

  Future<void> cancel() {
    _cancelRequested = true;
    return _service.cancel();
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_service.cancel());
    super.dispose();
  }
}
