import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nw_pad/features/nfc/data/platform_nfc_service.dart';
import 'package:nw_pad/features/nfc/domain/nfc_service.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('nw_pad/nfc_reader');
  late PlatformNfcService service;
  late List<Completer<Uint8List?>> detections;
  late bool completeOnCancel;

  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    service = PlatformNfcService();
    detections = [];
    completeOnCancel = true;
    binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      call,
    ) async {
      switch (call.method) {
        case 'scan':
          final detection = Completer<Uint8List?>();
          detections.add(detection);
          return detection.future;
        case 'cancelScan':
          if (completeOnCancel &&
              detections.isNotEmpty &&
              !detections.last.isCompleted) {
            detections.last.complete(null);
          }
          return null;
        default:
          throw MissingPluginException();
      }
    });
  });

  tearDown(() {
    binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null);
    debugDefaultTargetPlatformOverride = null;
  });

  test(
    'completed scan accepts a new scan and returns the new identifier',
    () async {
      for (final bytes in [
        [4, 171, 205],
        [5, 18, 239],
      ]) {
        final scan = service.scan(readerMessage: 'Scan');
        await Future<void>.delayed(Duration.zero);
        detections.last.complete(Uint8List.fromList(bytes));
        final result = await scan;
        expect(result.identifier, bytes.first == 4 ? '04:AB:CD' : '05:12:EF');
      }
      expect(detections, hasLength(2));
    },
  );

  test('cancel ignores a late detection and permits another scan', () async {
    completeOnCancel = false;
    final scan = service.scan(readerMessage: 'Scan');
    final cancelled = expectLater(scan, throwsA(isA<ScanCancelled>()));
    await Future<void>.delayed(Duration.zero);
    await service.cancel();
    detections.last.complete(Uint8List.fromList([1, 2, 3]));
    await cancelled;

    final next = service.scan(readerMessage: 'Scan');
    await Future<void>.delayed(Duration.zero);
    detections.last.complete(Uint8List.fromList([4, 5, 6]));
    expect((await next).identifier, '04:05:06');
  });

  test('activity pause cancels the pending scan', () async {
    final scan = service.scan(readerMessage: 'Scan');
    final cancelled = expectLater(scan, throwsA(isA<ScanCancelled>()));
    await Future<void>.delayed(Duration.zero);
    // Native onPause completes the outstanding request with no tag.
    detections.last.complete(null);
    await cancelled;
  });

  testWidgets('timeout releases the pending request and permits retry', (
    tester,
  ) async {
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final scan = service.scan(readerMessage: 'Scan');
    final timedOut = expectLater(
      scan,
      throwsA(
        isA<ScanFailure>().having(
          (failure) => failure.code,
          'code',
          ScanMessage.timedOut,
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 31));
    await timedOut;
    expect(detections.last.isCompleted, isTrue);

    final next = service.scan(readerMessage: 'Scan');
    await tester.pump();
    detections.last.complete(Uint8List.fromList([10, 11]));
    expect((await next).identifier, '0A:0B');
  });
}
