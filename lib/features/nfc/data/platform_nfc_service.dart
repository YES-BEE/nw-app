import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:nfc_manager/nfc_manager.dart';
import 'package:nfc_manager/nfc_manager_ios.dart';

import '../domain/nfc_service.dart';

class PlatformNfcService implements NfcService {
  static const _androidReader = MethodChannel('nw_pad/nfc_reader');
  Completer<ScanResult?>? _pending;

  bool get _supported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  @override
  Future<NfcStatus> availability() async {
    if (!_supported) return NfcStatus.unsupported;
    return switch (await NfcManager.instance.checkAvailability()) {
      NfcAvailability.enabled => NfcStatus.enabled,
      NfcAvailability.disabled => NfcStatus.disabled,
      NfcAvailability.unsupported => NfcStatus.unsupported,
    };
  }

  @override
  Future<ScanResult> scan({required String readerMessage}) async {
    if (_pending != null) {
      throw const ScanFailure(ScanMessage.alreadyScanning);
    }
    if (!_supported) {
      throw const ScanFailure(ScanMessage.unsupported);
    }
    final pending = Completer<ScanResult?>();
    _pending = pending;
    ScanFailure? failure;

    void discovered(List<int>? bytes) {
      if (pending.isCompleted) return;
      if (bytes == null) {
        pending.complete(null);
        return;
      }
      if (bytes.isEmpty) {
        failure = const ScanFailure(ScanMessage.missingIdentifier);
        pending.complete(null);
        return;
      }
      final identifier = bytes
          .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
          .join(':')
          .toUpperCase();
      pending.complete(
        ScanResult(identifier: identifier, scannedAt: DateTime.now().toUtc()),
      );
    }

    try {
      if (defaultTargetPlatform == TargetPlatform.android) {
        unawaited(
          _androidReader
              .invokeMethod<Uint8List>('scan')
              .then<void>(
                discovered,
                onError: (Object error, StackTrace stack) {
                  if (pending.isCompleted) return;
                  failure = ScanFailure(
                    error is PlatformException && error.code == 'unsupported'
                        ? ScanMessage.unsupported
                        : ScanMessage.sessionEnded,
                  );
                  pending.complete(null);
                },
              ),
        );
      } else {
        await NfcManager.instance.startSession(
          pollingOptions: {
            NfcPollingOption.iso14443,
            NfcPollingOption.iso15693,
          },
          alertMessageIos: readerMessage,
          invalidateAfterFirstReadIos: false,
          onSessionErrorIos: (error) {
            if (pending.isCompleted) return;
            failure = switch (error.code) {
              NfcReaderErrorCodeIos
                  .readerSessionInvalidationErrorUserCanceled =>
                null,
              NfcReaderErrorCodeIos
                  .readerSessionInvalidationErrorSessionTimeout =>
                const ScanFailure(ScanMessage.timedOut),
              _ => const ScanFailure(ScanMessage.sessionEnded),
            };
            pending.complete(null);
          },
          onDiscovered: (tag) {
            if (pending.isCompleted) return;
            try {
              final bytes =
                  MiFareIos.from(tag)?.identifier ??
                  Iso15693Ios.from(tag)?.identifier ??
                  Iso7816Ios.from(tag)?.identifier;
              if (bytes == null || bytes.isEmpty) {
                failure = const ScanFailure(ScanMessage.missingIdentifier);
                pending.complete(null);
                return;
              }
              discovered(bytes);
            } on Exception {
              failure = const ScanFailure(ScanMessage.readFailed);
              pending.complete(null);
            }
          },
        );
      }
      final result = await pending.future.timeout(
        const Duration(seconds: 30),
        onTimeout: () => throw const ScanFailure(ScanMessage.timedOut),
      );
      if (failure != null) throw failure!;
      if (result == null) throw const ScanCancelled();
      return result;
    } finally {
      // Prevent late native callbacks from changing a completed/timed-out scan.
      if (!pending.isCompleted) pending.complete(null);
      try {
        if (defaultTargetPlatform == TargetPlatform.android) {
          // End the logical scan, but keep native reader mode until onPause.
          await _androidReader.invokeMethod<void>('cancelScan');
        } else {
          await NfcManager.instance.stopSession();
        }
      } on Exception {
        // iOS may already have invalidated the session on cancellation.
      } finally {
        _pending = null;
      }
    }
  }

  @override
  Future<void> cancel() async {
    final pending = _pending;
    if (pending != null && !pending.isCompleted) pending.complete(null);
  }
}
