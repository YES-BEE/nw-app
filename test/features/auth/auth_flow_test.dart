import '../../support/test_resources.dart';
import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:nw_pad/app/app.dart';
import 'package:nw_pad/features/auth/domain/auth_models.dart';
import 'package:nw_pad/features/auth/presentation/auth_controller.dart';
import 'package:nw_pad/features/auth/presentation/pin_input.dart';
import 'package:nw_pad/app/app_theme.dart';
import 'package:nw_pad/features/nfc/presentation/nfc_home.dart';

import '../../support/auth_fakes.dart';
import '../../support/nfc_fakes.dart';
import '../../support/test_app.dart';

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

Finder get authInputs => find.byType(TextFormField);

void main() {
  testWidgets(
    'PIN textbox fits narrow layouts with larger text and visible validation',
    (tester) async {
      final pin = TextEditingController();
      final form = GlobalKey<FormState>();
      await tester.pumpWidget(
        TestApp(
          theme: AppTheme.standard,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(1.6)),
            child: child!,
          ),
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 224,
                child: Form(
                  key: form,
                  child: PinInput(
                    label: 'PIN',
                    controller: pin,
                    requiredMessage: 'Enter your PIN.',
                    onChanged: () {},
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(TextFormField), findsOneWidget);
      expect(find.text('Enter 4-digit PIN'), findsOneWidget);
      expect(form.currentState!.validate(), isFalse);
      await tester.pump();
      expect(find.text('Enter your PIN.'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      pin.dispose();
    },
  );

  testWidgets(
    'login uses one full-width masked PIN textbox with a four-digit placeholder',
    (tester) async {
      final api = FakeAuthApi();
      final controller = AuthController(api: api, store: MemorySessionStore());
      await mount(tester, controller);
      await tester.pumpAndSettle();
      final fields = authInputs;
      expect(find.byType(TextFormField), findsNWidgets(2));
      expect(find.text('Enter 4-digit PIN'), findsOneWidget);
      final pin = fields.at(1);
      final input = tester.widget<EditableText>(
        find.descendant(of: pin, matching: find.byType(EditableText)),
      );
      expect(input.obscureText, isTrue);
      expect(input.keyboardType, const TextInputType.numberWithOptions());
      expect(
        input.inputFormatters!
            .whereType<LengthLimitingTextInputFormatter>()
            .single
            .maxLength,
        4,
      );
      final username = tester.getRect(fields.first);
      final pinRect = tester.getRect(pin);
      expect(pinRect.left, closeTo(username.left, 0.01));
      expect(pinRect.right, closeTo(username.right, 0.01));
      expect(find.text('Enter 4-digit PIN'), findsOneWidget);
      await tester.enterText(fields.first, 'operator');
      await tester.enterText(pin, '12');
      await submit(tester);
      expect(find.text('Enter exactly 4 digits.'), findsOneWidget);
      expect(api.calls, isEmpty);
      await tester.enterText(pin, 'A0 1-2.3xyz456');
      expect(tester.widget<TextFormField>(pin).controller!.text, '0123');
      expect(find.byTooltip('Show PIN'), findsNothing);
      expect(find.byIcon(Icons.visibility_outlined), findsNothing);
      expect(
        tester
            .widget<EditableText>(
              find.descendant(of: pin, matching: find.byType(EditableText)),
            )
            .obscureText,
        isTrue,
      );
      expect(
        tester
            .widget<EditableText>(
              find.descendant(of: pin, matching: find.byType(EditableText)),
            )
            .keyboardType,
        const TextInputType.numberWithOptions(),
      );
      await tester.enterText(pin, '0012');
      await submit(tester);
      expect(api.lastLoginPassword, '0012');
      expect(find.byType(NfcHome), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'change PIN validates both four-digit fields and preserves leading zeros',
    (tester) async {
      final api = FakeAuthApi()..mustChangePassword = true;
      final controller = AuthController(api: api, store: MemorySessionStore());
      await mount(tester, controller);
      await tester.pumpAndSettle();
      await tester.enterText(authInputs.first, 'operator');
      await tester.enterText(authInputs.last, '0123');
      await submit(tester);
      final fields = authInputs;
      expect(find.text('Current PIN'), findsOneWidget);
      expect(find.text('New PIN'), findsOneWidget);
      expect(find.byTooltip('Show PIN'), findsNothing);
      expect(find.byIcon(Icons.visibility_outlined), findsNothing);
      expect(find.text('Enter 4-digit PIN'), findsNWidgets(2));
      await tester.tap(fields.first);
      await tester.pump();
      await tester.testTextInput.receiveAction(TextInputAction.next);
      await tester.pump();
      expect(
        tester
            .widget<EditableText>(find.byType(EditableText).last)
            .focusNode
            .hasFocus,
        isTrue,
      );
      for (final input in tester.widgetList<EditableText>(
        find.byType(EditableText),
      )) {
        expect(input.obscureText, isTrue);
        expect(input.keyboardType, const TextInputType.numberWithOptions());
        expect(
          input.inputFormatters!
              .whereType<LengthLimitingTextInputFormatter>()
              .single
              .maxLength,
          4,
        );
      }
      await tester.enterText(fields.first, '12');
      await tester.enterText(fields.last, '9876');
      await submit(tester, 'Change PIN');
      expect(api.changes, 0);
      expect(find.text('Enter exactly 4 digits.'), findsOneWidget);
      await tester.enterText(fields.first, '0123');
      await tester.enterText(fields.last, '22');
      await submit(tester, 'Change PIN');
      expect(api.changes, 0);
      await tester.enterText(fields.last, 'a00b56.7');
      expect(
        tester.widget<TextFormField>(fields.last).controller!.text,
        '0056',
      );
      await submit(tester, 'Change PIN');
      expect(api.lastCurrentPassword, '0123');
      expect(api.lastNewPassword, '0056');
      expect(find.byType(NfcHome), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('login shows a spinner inside the disabled submit button', (
    tester,
  ) async {
    final gate = Completer<AccessToken>();
    final api = FakeAuthApi()..loginGate = gate;
    final controller = AuthController(api: api, store: MemorySessionStore());
    await mount(tester, controller);
    await tester.pumpAndSettle();
    await tester.enterText(authInputs.at(0), 'operator');
    await tester.enterText(authInputs.at(1), '1234');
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
    expect(find.text('Enter your PIN.'), findsOneWidget);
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
      await tester.enterText(authInputs.at(0), 'operator');
      await tester.enterText(authInputs.at(1), '0123');
      await submit(tester);
      expect(find.byType(NfcHome), findsNothing);
      expect(find.text('Back to scanner'), findsNothing);
      api.issueFailures = 1;
      await tester.enterText(authInputs.at(0), '0123');
      await tester.enterText(authInputs.at(1), '5678');
      await submit(tester, 'Change PIN');
      expect(authInputs, findsNothing);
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
    expect(authInputs, findsNWidgets(2));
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
    await tester.enterText(authInputs.at(0), 'operator');
    await tester.enterText(authInputs.at(1), '9999');
    await submit(tester);
    expect(find.byType(NfcHome), findsNothing);
    expect(
      find.text(
        'Unable to sign in. Check your username and PIN and try again.',
      ),
      findsOneWidget,
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
