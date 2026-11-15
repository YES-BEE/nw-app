import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nw_pad/app/app.dart';
import 'package:nw_pad/features/nfc/domain/nfc_service.dart';

import 'support/auth_fakes.dart';
import 'support/nfc_fakes.dart';

class SuccessfulNfcService implements NfcService {
  String? lastReaderMessage;

  @override
  Future<NfcStatus> availability() async => NfcStatus.enabled;

  @override
  Future<void> cancel() async {}

  @override
  Future<ScanResult> scan({required String readerMessage}) async {
    lastReaderMessage = readerMessage;
    return ScanResult(identifier: '04:AB:CD', scannedAt: DateTime.utc(2026));
  }
}

void main() {
  testWidgets('unsupported devices show guidance and disable scanning', (
    tester,
  ) async {
    await tester.pumpWidget(
      NwPadApp(
        nfcService: UnsupportedNfcService(),
        authController: createAuthenticatedController(),
        locale: const Locale('en'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('NW Pad'), findsOneWidget);
    expect(
      find.text('NFC scanning is not available on this device.'),
      findsOneWidget,
    );
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('an unsupported locale falls back to English', (tester) async {
    await tester.pumpWidget(
      NwPadApp(
        nfcService: UnsupportedNfcService(),
        authController: createAuthenticatedController(),
        locale: const Locale('fr'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Scan an NW Pad tag'), findsOneWidget);
    expect(
      Localizations.localeOf(
        tester.element(find.byType(Scaffold)),
      ).languageCode,
      'en',
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('English scanning shows NW Pad instructions and result', (
    tester,
  ) async {
    final service = SuccessfulNfcService();
    await tester.pumpWidget(
      NwPadApp(
        nfcService: service,
        authController: createAuthenticatedController(),
        locale: const Locale('en'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Scan NFC tag'));
    await tester.pumpAndSettle();
    expect(service.lastReaderMessage, 'Hold your iPhone near the NW Pad tag.');
    expect(find.text('Tag scanned successfully.'), findsOneWidget);
    expect(find.text('Tag identifier'), findsOneWidget);
    expect(find.text('04:AB:CD'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
