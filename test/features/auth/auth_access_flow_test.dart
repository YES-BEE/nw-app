import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nw_pad/app/app.dart';
import 'package:nw_pad/app/production_workspace.dart';
import 'package:nw_pad/core/network/authenticated_api_client.dart';
import 'package:nw_pad/features/auth/domain/auth_models.dart';
import 'package:nw_pad/features/auth/presentation/auth_controller.dart';
import 'package:nw_pad/features/nfc/domain/nfc_service.dart';
import 'package:nw_pad/features/nfc/presentation/scan_sheet.dart';
import '../../support/auth_fakes.dart';
import '../../support/receiving_api_fake.dart';
import '../../support/test_resources.dart';

class PendingNfc implements NfcService {
  int cancellations = 0;
  Completer<ScanResult>? read;
  @override
  Future<NfcStatus> availability() async => NfcStatus.enabled;
  @override
  Future<ScanResult> scan({required String readerMessage}) {
    read = Completer<ScanResult>();
    return read!.future;
  }

  @override
  Future<void> cancel() async {
    cancellations++;
    if (read != null && !read!.isCompleted) {
      read!.completeError(const ScanCancelled());
    }
  }
}

class EmptyStyles implements ResourceApi {
  final paths = <String>[];
  @override
  Future<Map<String, Object?>> request(
    String token,
    String path, {
    String method = 'GET',
    Map<String, Object?>? body,
  }) async {
    paths.add(path);
    if (!path.startsWith('styles?')) {
      throw StateError('Unexpected request: $path');
    }
    return {'items': <Object?>[], 'page': 0, 'size': 10, 'totalElements': 0};
  }
}

void main() {
  testWidgets(
    'deactivation dismisses an active NFC sheet, cancels reading and explains sign-out',
    (tester) async {
      final api = FakeAuthApi();
      final store = MemorySessionStore();
      final auth = AuthController(api: api, store: store);
      final nfc = PendingNfc();
      await auth.signIn('operator', '1234');
      await tester.pumpWidget(
        NwPadApp(
          nfcService: nfc,
          authController: auth,
          resourceClient: testResources(auth),
          locale: const Locale('en'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Scan NFC tag'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(ScanSheet), findsOneWidget);
      expect(nfc.read, isNotNull);
      api.calls.clear();
      await expectLater(
        auth.authorize<void>(
          (_) async => throw const ApiFailure(
            ApiFailureKind.credentials,
            status: 401,
            code: 'ACCOUNT_DEACTIVATED',
          ),
        ),
        throwsA(isA<ApiFailure>()),
      );
      await tester.pumpAndSettle();
      expect(find.byType(ScanSheet), findsNothing);
      expect(nfc.cancellations, greaterThan(0));
      expect(store.value, isNull);
      expect(find.text('Your account has been deactivated'), findsOneWidget);
      expect(api.calls, isNot(contains('refresh')));
      expect(find.byType(TextFormField), findsNWidgets(2));
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'role access changes close active scans and show the required sign-in message',
    (tester) async {
      final api = FakeAuthApi();
      final store = MemorySessionStore();
      final auth = AuthController(api: api, store: store);
      final nfc = PendingNfc();
      await auth.signIn('operator', '1234');
      await tester.pumpWidget(
        NwPadApp(
          nfcService: nfc,
          authController: auth,
          resourceClient: testResources(auth),
          locale: const Locale('en'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Scan NFC tag'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(ScanSheet), findsOneWidget);
      expect(nfc.read, isNotNull);
      api.calls.clear();
      await expectLater(
        auth.authorize<void>(
          (_) async => throw const ApiFailure(
            ApiFailureKind.credentials,
            status: 401,
            code: 'ACCESS_CHANGED',
          ),
        ),
        throwsA(isA<ApiFailure>()),
      );
      await tester.pumpAndSettle();
      expect(find.byType(ScanSheet), findsNothing);
      expect(nfc.cancellations, greaterThan(0));
      expect(store.value, isNull);
      expect(
        find.text('Your access has changed, please sign in again'),
        findsOneWidget,
      );
      expect(api.calls, isNot(contains('refresh')));
      expect(find.byType(TextFormField), findsNWidgets(2));
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'assignment changes discard an existing scan sheet even when role is unchanged',
    (tester) async {
      final api = FakeAuthApi()
        ..profileOverride = const AuthProfile(
          username: 'operator',
          displayName: 'Operator',
          mustChangePassword: false,
          processScope: {'one/wash'},
        );
      final auth = AuthController(api: api, store: MemorySessionStore());
      final nfc = PendingNfc();
      await auth.signIn('operator', '1234');
      await tester.pumpWidget(
        NwPadApp(
          nfcService: nfc,
          authController: auth,
          resourceClient: testResources(auth),
          locale: const Locale('en'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Scan NFC tag'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(ScanSheet), findsOneWidget);
      final cancellations = nfc.cancellations;
      await auth.refreshProfile();
      await tester.pump();
      expect(find.byType(ScanSheet), findsOneWidget);
      expect(nfc.cancellations, cancellations);
      api.profileOverride = const AuthProfile(
        username: 'operator',
        displayName: 'Operator',
        mustChangePassword: false,
        processScope: {'two/dry'},
      );
      await auth.refreshProfile();
      await tester.pumpAndSettle();
      expect(find.byType(ScanSheet), findsNothing);
      expect(nfc.cancellations, greaterThan(0));
      expect(auth.stage, AuthStage.authenticated);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'a configurator opens the preparation workspace without process or station assignments',
    (tester) async {
      final api = FakeAuthApi()
        ..profileOverride = const AuthProfile(
          username: 'config',
          displayName: 'Configurator',
          mustChangePassword: false,
          role: 'STYLE_CONFIGURATOR',
          moduleKeys: {'lots'},
        );
      final auth = AuthController(api: api, store: MemorySessionStore());
      final resource = EmptyStyles();
      await auth.signIn('config', '1234');
      await tester.pumpWidget(
        NwPadApp(
          nfcService: PendingNfc(),
          authController: auth,
          resourceClient: AuthenticatedApiClient(
            transport: resource,
            session: auth,
          ),
          locale: const Locale('en'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(ProductionWorkspace), findsOneWidget);
      expect(resource.paths, isNotEmpty);
      expect(resource.paths, everyElement(startsWith('styles?')));
      expect(
        find.textContaining('No active processes are assigned'),
        findsNothing,
      );
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'a process manager without active assignments sees an explanation without requesting notifications',
    (tester) async {
      tester.view.physicalSize = const Size(390, 1100);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final api = ReceivingApiFake()..assignments.clear();
      final auth = AuthController(api: api, store: MemorySessionStore());
      await auth.signIn('manager', '1234');
      await tester.pumpWidget(
        NwPadApp(
          nfcService: PendingNfc(),
          authController: auth,
          resourceClient: AuthenticatedApiClient(transport: api, session: auth),
          locale: const Locale('en'),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text(
          'No active processes are assigned to your account. Ask your administrator to update your assignments.',
        ),
        findsOneWidget,
      );
      expect(api.requests.where((p) => p.startsWith('notifications')), isEmpty);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
