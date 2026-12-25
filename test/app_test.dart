import 'support/test_resources.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nw_pad/app/app.dart';
import 'package:nw_pad/app/app_theme.dart';
import 'package:nw_pad/features/nfc/presentation/scan_sheet.dart';
import 'package:nw_pad/l10n/generated/app_localizations.dart';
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
  testWidgets('scanner fits a narrow phone with larger system text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.standard,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 640),
            textScaler: TextScaler.linear(1.5),
          ),
          child: ScanSheet(service: SuccessfulNfcService()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.text('Scan NFC tag'));
    await tester.tap(find.text('Scan NFC tag'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Tag scanned successfully.'), findsOneWidget);
    expect(find.text('Latest scan'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('unsupported devices show guidance and disable scanning', (
    tester,
  ) async {
    final auth = createAuthenticatedController();
    await tester.pumpWidget(
      NwPadApp(
        resourceClient: testResources(auth),
        nfcService: UnsupportedNfcService(),
        authController: auth,
        locale: const Locale('en'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('NW Pad'), findsOneWidget);
    expect(find.text('Welcome, operator'), findsOneWidget);
    await tester.tap(find.text('Scan NFC tag'));
    await tester.pumpAndSettle();
    expect(
      find.text('NFC scanning is not available on this device.'),
      findsOneWidget,
    );
    expect(
      tester
          .widget<FilledButton>(
            find.descendant(
              of: find.byType(ScanSheet),
              matching: find.byType(FilledButton),
            ),
          )
          .onPressed,
      isNull,
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('an unsupported locale falls back to English', (tester) async {
    final auth = createAuthenticatedController();
    await tester.pumpWidget(
      NwPadApp(
        resourceClient: testResources(auth),
        nfcService: UnsupportedNfcService(),
        authController: auth,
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
    final auth = createAuthenticatedController();
    await tester.pumpWidget(
      NwPadApp(
        resourceClient: testResources(auth),
        nfcService: service,
        authController: auth,
        locale: const Locale('en'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Scan NFC tag'));
    await tester.tap(find.text('Scan NFC tag'));
    await tester.pumpAndSettle();
    expect(service.lastReaderMessage, 'Hold your iPhone near the NW Pad tag.');
    expect(find.text('Tag scanned successfully.'), findsOneWidget);
    expect(find.text('Tag identifier'), findsNothing);
    expect(find.text('Latest scan'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
