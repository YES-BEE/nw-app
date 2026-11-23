import '../../support/test_resources.dart';
import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nw_pad/app/app.dart';
import 'package:nw_pad/features/auth/domain/auth_models.dart';
import 'package:nw_pad/features/auth/presentation/auth_controller.dart';
import 'package:nw_pad/features/nfc/presentation/nfc_home.dart';

import '../../support/auth_fakes.dart';
import '../../support/nfc_fakes.dart';

Future<void> mount(WidgetTester tester, AuthController controller) =>
    tester.pumpWidget(
      NwPadApp(
        resourceClient: testResources(controller),
        nfcService: UnsupportedNfcService(),
        authController: controller,

        locale: const Locale('en'),
      ),
    );

Future<void> submit(WidgetTester tester, [String label = 'Sign In']) async {
  final button = find.widgetWithText(FilledButton, label);
  await tester.ensureVisible(button);
  await tester.tap(button);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('login shows a spinner inside the disabled submit button', (
    tester,
  ) async {
    final gate = Completer<AccessToken>();
    final api = FakeAuthApi()..loginGate = gate;
    final controller = AuthController(api: api, store: MemorySessionStore());
    await mount(tester, controller);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), 'operator');
    await tester.enterText(find.byType(TextFormField).at(1), 'secret');
    await tester.ensureVisible(find.byType(FilledButton));
    await tester.tap(find.byType(FilledButton));
    await tester.pump();
    expect(
      find.descendant(
        of: find.byType(FilledButton),
        matching: find.byType(CircularProgressIndicator),
      ),
      findsOneWidget,
    );
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
    gate.complete(testAccess());
    await tester.pumpAndSettle();
    expect(find.byType(NfcHome), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('fresh app shows login and validates empty fields', (
    tester,
  ) async {
    final api = FakeAuthApi();
    final controller = AuthController(api: api, store: MemorySessionStore());
    await mount(tester, controller);
    await tester.pumpAndSettle();
    expect(find.byType(NfcHome), findsNothing);
    expect(find.text('Welcome to NW Pad'), findsOneWidget);
    await submit(tester);
    expect(find.text('Enter your username.'), findsOneWidget);
    expect(find.text('Enter your password.'), findsOneWidget);
    expect(api.calls, isEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'mandatory change blocks scanning and finishing retry hides password fields',
    (tester) async {
      final api = FakeAuthApi()..mustChangePassword = true;
      final controller = AuthController(api: api, store: MemorySessionStore());
      await mount(tester, controller);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).at(0), 'operator');
      await tester.enterText(find.byType(TextFormField).at(1), 'initial');
      await submit(tester);
      expect(find.byType(NfcHome), findsNothing);
      expect(find.text('Back to scanner'), findsNothing);
      api.issueFailures = 1;
      await tester.enterText(find.byType(TextFormField).at(0), 'initial');
      await tester.enterText(find.byType(TextFormField).at(1), 'replacement');
      await submit(tester, 'Change password');
      expect(find.byType(TextFormField), findsNothing);
      expect(find.text('Finish session setup'), findsOneWidget);
      await submit(tester, 'Finish session setup');
      expect(find.byType(NfcHome), findsOneWidget);
      expect(api.changes, 1);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('logout removes the scanner even when backend revocation fails', (
    tester,
  ) async {
    final api = FakeAuthApi()..failLogout = true;
    final controller = AuthController(
      api: api,
      store: MemorySessionStore(testSession()),
    );
    await mount(tester, controller);
    await tester.pumpAndSettle();
    expect(find.byType(PopupMenuButton), findsNothing);
    await tester.tap(find.byTooltip('Log out'));
    await tester.pumpAndSettle();
    expect(find.byType(NfcHome), findsNothing);
    expect(find.byType(TextFormField), findsNWidgets(2));
    expect(controller.stage, AuthStage.signedOut);
    expect(api.calls.last, 'logout');
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('wrong login credentials stay on the login screen', (
    tester,
  ) async {
    final api = FakeAuthApi()
      ..loginFailure = const ApiFailure(
        ApiFailureKind.credentials,
        status: 401,
      );
    final controller = AuthController(api: api, store: MemorySessionStore());
    await mount(tester, controller);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), 'operator');
    await tester.enterText(find.byType(TextFormField).at(1), 'incorrect');
    await submit(tester);
    expect(find.byType(NfcHome), findsNothing);
    expect(
      find.text(
        'Unable to sign in. Check your username and password and try again.',
      ),
      findsOneWidget,
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
