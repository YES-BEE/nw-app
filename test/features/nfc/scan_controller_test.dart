import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:nw_pad/features/nfc/domain/nfc_service.dart';
import 'package:nw_pad/features/nfc/presentation/scan_controller.dart';

class FakeNfcService implements NfcService {
  NfcStatus status = NfcStatus.enabled;
  int scans = 0;
  final pending = Completer<ScanResult>();
  Completer<NfcStatus>? availabilityGate;

  @override
  Future<NfcStatus> availability() async =>
      availabilityGate == null ? status : await availabilityGate!.future;

  @override
  Future<ScanResult> scan({required String readerMessage}) {
    scans++;
    return pending.future;
  }

  @override
  Future<void> cancel() async {
    if (scans > 0 && !pending.isCompleted) {
      pending.completeError(const ScanCancelled());
    }
  }
}

void main() {
  late FakeNfcService service;
  late ScanController controller;

  setUp(() {
    service = FakeNfcService();
    controller = ScanController(service);
  });
  tearDown(() => controller.dispose());

  test(
    'disabled or unsupported devices do not start native sessions',
    () async {
      for (final status in [NfcStatus.disabled, NfcStatus.unsupported]) {
        service.status = status;
        await controller.scan(readerMessage: 'Test reader prompt');
        expect(controller.status, status);
        expect(controller.busy, isFalse);
      }
      expect(service.scans, 0);
    },
  );

  test(
    'successful scan exposes the identifier and prevents concurrent scans',
    () async {
      final scan = controller.scan(readerMessage: 'Test reader prompt');
      await Future<void>.delayed(Duration.zero);
      await controller.scan(readerMessage: 'Test reader prompt');
      expect(service.scans, 1);
      expect(controller.busy, isTrue);
      service.pending.complete(
        ScanResult(identifier: '04:AB:CD', scannedAt: DateTime.utc(2026)),
      );
      await scan;
      expect(controller.result?.identifier, '04:AB:CD');
      expect(controller.busy, isFalse);
    },
  );

  test('cancellation returns the scanner to idle', () async {
    final scan = controller.scan(readerMessage: 'Test reader prompt');
    await Future<void>.delayed(Duration.zero);
    await controller.cancel();
    await scan;
    expect(controller.busy, isFalse);
    expect(controller.result, isNull);
    expect(controller.message, ScanMessage.cancelled);
  });

  test(
    'cancellation during availability check prevents native startup',
    () async {
      service.availabilityGate = Completer<NfcStatus>();
      final scan = controller.scan(readerMessage: 'Test reader prompt');
      await controller.cancel();
      service.availabilityGate!.complete(NfcStatus.enabled);
      await scan;
      expect(service.scans, 0);
      expect(controller.busy, isFalse);
    },
  );

  test('known scan errors are visible and allow retry', () async {
    final scan = controller.scan(readerMessage: 'Test reader prompt');
    await Future<void>.delayed(Duration.zero);
    service.pending.completeError(const ScanFailure(ScanMessage.timedOut));
    await scan;
    expect(controller.message, ScanMessage.timedOut);
    expect(controller.busy, isFalse);
  });

  test(
    'platform errors produce a useful message without exposing internals',
    () async {
      final scan = controller.scan(readerMessage: 'Test reader prompt');
      await Future<void>.delayed(Duration.zero);
      service.pending.completeError(Exception('native details'));
      await scan;
      expect(controller.message, ScanMessage.failed);
      expect(controller.busy, isFalse);
    },
  );
}
