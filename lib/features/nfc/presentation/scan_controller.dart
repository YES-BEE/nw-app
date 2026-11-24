import 'scan_processing.dart';
import '../../../core/network/api_failure.dart';

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../domain/nfc_service.dart';

class ScanController extends ChangeNotifier {
  ScanController(this._service, {ScanResultProcessor? processResult})
    : _processResult = processResult;

  final NfcService _service;
  final ScanResultProcessor? _processResult;
  NfcStatus? status;
  ScanResult? result;
  ScanMessage? message;
  bool busy = false;
  bool processing = false;
  String? feedback;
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
      feedback = null;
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
    feedback = null;
    _changed();
    try {
      status = await _service.availability();
      if (_disposed) return;
      if (_cancelRequested) throw const ScanCancelled();
      if (status != NfcStatus.enabled) return;
      result = await _service.scan(readerMessage: readerMessage);
      if (_disposed) return;
      if (_cancelRequested) throw const ScanCancelled();
      if (_processResult case final process?) {
        processing = true;
        _changed();
        feedback = await process(result!);
        if (_disposed) return;
      }
      message = ScanMessage.succeeded;
    } on ScanCancelled {
      message = ScanMessage.cancelled;
    } on ScanFailure catch (error) {
      message = error.code;
    } on ApiFailure catch (error) {
      // The transport extracts the backend's detail/message. Keep it intact
      // instead of replacing business errors with frontend code mappings.
      feedback = error.message;
      message = ScanMessage.failed;
    } on ScanProcessingFailure catch (error) {
      feedback = error.message;
      message = ScanMessage.failed;
    } on Exception {
      message = ScanMessage.failed;
    } finally {
      busy = false;
      processing = false;
      _changed();
    }
  }

  Future<void> cancel() {
    if (processing) return Future<void>.value();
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
