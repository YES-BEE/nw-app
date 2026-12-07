import '../../support/test_resources.dart';
import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nw_pad/app/app.dart';
import 'package:nw_pad/features/auth/domain/auth_models.dart';
import 'package:nw_pad/features/auth/presentation/auth_controller.dart';
import 'package:nw_pad/features/auth/presentation/credential_input.dart';
import 'package:nw_pad/features/auth/domain/credential_policy.dart';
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
                  child: CredentialInput(
                    rules: CredentialPolicy.fromJson(
                      testCredentialPolicy(),
                    ).newCredential,
                    hint: 'Enter 4-digit PIN',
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
    'password factories preserve exact login credentials and use text input',
    (tester) async {
      final api = FakeAuthApi()
        ..policyResponse = testCredentialPolicy(mode: 'PASSWORD');
      final controller = AuthController(api: api, store: MemorySessionStore());
      await mount(tester, controller);
      await tester.pumpAndSettle();
      expect(find.text('Enter your password'), findsOneWidget);
      final input = tester.widget<EditableText>(find.byType(EditableText).last);
      expect(input.obscureText, isTrue);
      expect(input.keyboardType, TextInputType.visiblePassword);
      final fields = authInputs;
      final username = tester.getRect(fields.first);
      final secret = tester.getRect(fields.last);
      expect(secret.left, closeTo(username.left, 0.01));
      expect(secret.right, closeTo(username.right, 0.01));
      expect(find.byIcon(Icons.visibility_outlined), findsNothing);
      await tester.enterText(fields.first, 'operator');
      await tester.enterText(fields.last, 'short');
      await submit(tester);
      expect(api.calls, isEmpty);
      expect(find.text('Enter between 12 and 128 characters.'), findsOneWidget);
      await tester.enterText(fields.last, '  Old password 0012  ');
      await submit(tester);
      expect(api.lastLoginPassword, '  Old password 0012  ');
      expect(find.byType(NfcHome), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'PIN factory login uses a numeric keypad and rejects non-PIN input',
    (tester) async {
      final api = FakeAuthApi();
      final controller = AuthController(api: api, store: MemorySessionStore());
      await mount(tester, controller);
      await tester.pumpAndSettle();
      expect(find.text('PIN'), findsOneWidget);
      expect(find.text('Enter 4-digit PIN'), findsOneWidget);
      final input = tester.widget<EditableText>(find.byType(EditableText).last);
      expect(input.keyboardType, const TextInputType.numberWithOptions());
      await tester.enterText(authInputs.first, 'operator');
      await tester.enterText(authInputs.last, '12');
      await submit(tester);
      expect(api.calls, isEmpty);
      expect(find.text('Enter exactly 4 digits.'), findsOneWidget);
      for (final invalid in ['text', '\u0661\u0662\u0663\u0664']) {
        await tester.enterText(authInputs.last, invalid);
        expect(
          tester.widget<TextFormField>(authInputs.last).controller!.text,
          isEmpty,
        );
      }
      await tester.enterText(authInputs.last, 'a00b12-3456');
      expect(
        tester.widget<TextFormField>(authInputs.last).controller!.text,
        '0012',
      );
      await submit(tester);
      expect(api.lastLoginPassword, '0012');
      expect(find.byType(NfcHome), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'PIN factories validate both current and new credentials as four digits',
    (tester) async {
      final api = FakeAuthApi()..mustChangePassword = true;
      final controller = AuthController(api: api, store: MemorySessionStore());
      await mount(tester, controller);
      await tester.pumpAndSettle();
      await tester.enterText(authInputs.first, 'operator');
      await tester.enterText(authInputs.last, '0012');
      await submit(tester);
      expect(find.text('Current PIN'), findsOneWidget);
      expect(find.text('New PIN'), findsOneWidget);
      final inputs = tester
          .widgetList<EditableText>(find.byType(EditableText))
          .toList();
      expect(
        inputs.first.keyboardType,
        const TextInputType.numberWithOptions(),
      );
      expect(inputs.last.keyboardType, const TextInputType.numberWithOptions());
      expect(inputs.every((field) => field.obscureText), isTrue);
      await tester.enterText(authInputs.first, '0012');
      await tester.enterText(authInputs.last, '22');
      await submit(tester, 'Change PIN');
      expect(api.changes, 0);
      expect(find.text('Enter exactly 4 digits.'), findsOneWidget);
      await tester.enterText(authInputs.last, 'a00b56-789');
      expect(
        tester.widget<TextFormField>(authInputs.last).controller!.text,
        '0056',
      );
      await tester.enterText(authInputs.first, '12');
      await submit(tester, 'Change PIN');
      expect(api.changes, 0);
      expect(find.text('Enter exactly 4 digits.'), findsOneWidget);
      await tester.enterText(authInputs.first, 'a00b12-345');
      expect(
        tester.widget<TextFormField>(authInputs.first).controller!.text,
        '0012',
      );
      await submit(tester, 'Change PIN');
      expect(api.lastCurrentPassword, '0012');
      expect(api.lastNewPassword, '0056');
      expect(find.byType(NfcHome), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'password mode validates Unicode code points and preserves whitespace',
    (tester) async {
      final api = FakeAuthApi()
        ..policyResponse = testCredentialPolicy(
          mode: 'PASSWORD',
          min: 3,
          max: 5,
        )
        ..mustChangePassword = true;
      final controller = AuthController(api: api, store: MemorySessionStore());
      await mount(tester, controller);
      await tester.pumpAndSettle();
      await tester.enterText(authInputs.first, 'operator');
      await tester.enterText(authInputs.last, '0012');
      await submit(tester);
      expect(find.text('New password'), findsOneWidget);
      await tester.enterText(authInputs.first, 'too long');
      await tester.enterText(authInputs.last, 'abc');
      await submit(tester, 'Change password');
      expect(api.changes, 0);
      expect(find.text('Enter between 3 and 5 characters.'), findsOneWidget);
      await tester.enterText(authInputs.first, '0012');
      await tester.enterText(authInputs.last, '');
      await tester.enterText(authInputs.last, '\u{1f600}\u{1f600}');
      await submit(tester, 'Change password');
      expect(api.changes, 0);
      expect(find.text('Enter between 3 and 5 characters.'), findsOneWidget);
      await tester.enterText(authInputs.last, ' \u{1f600} ');
      await submit(tester, 'Change password');
      expect(api.lastNewPassword, ' \u{1f600} ');
      expect(api.lastCurrentPassword, '0012');
      expect(find.byType(NfcHome), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'policy failure blocks credentials until an explicit retry succeeds',
    (tester) async {
      final api = FakeAuthApi()
        ..policyFailure = const ApiFailure(ApiFailureKind.network);
      final controller = AuthController(api: api, store: MemorySessionStore());
      await mount(tester, controller);
      await tester.pumpAndSettle();
      expect(authInputs, findsNothing);
      expect(api.calls, isEmpty);
      api.policyFailure = null;
      await submit(tester, 'Retry');
      expect(authInputs, findsNWidgets(2));
      expect(api.policyCalls, 2);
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
        'Unable to sign in. Check your username and PIN or password and try again.',
      ),
      findsOneWidget,
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
