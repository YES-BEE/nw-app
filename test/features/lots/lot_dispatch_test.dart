import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nw_pad/app/app.dart';
import 'package:nw_pad/app/production_workspace.dart';
import 'package:nw_pad/core/network/authenticated_api_client.dart';
import 'package:nw_pad/features/auth/domain/auth_models.dart';
import 'package:nw_pad/features/auth/presentation/auth_controller.dart';
import 'package:nw_pad/features/lots/presentation/lot_receiving_page.dart';
import '../../support/auth_fakes.dart';
import '../../support/nfc_fakes.dart';
import '../../support/production_api_fake.dart';
import '../../support/test_app.dart';

const receipt = <String, Object?>{
  'lotId': 'lot-1',
  'lotNumber': 'LOT-01',
  'styleNumber': 'STYLE-01',
  'visitId': 'visit-1',
  'destinationStationId': 'station-1',
  'destinationStation': 'STATION-01',
};

class DispatchApi extends ProductionApiFake {
  String status = 'READY';
  int sequence = 1;
  bool linked = true;
  bool manager = false;
  bool notified = false;
  int inboxReads = 0;
  ApiFailure? dispatchFailure;
  Completer<Map<String, Object?>>? dispatchGate;
  int dispatchCalls = 0;
  String? dispatchMethod;
  Map<String, Object?>? dispatchBody;

  @override
  Future<AuthProfile> profile(String token) async => AuthProfile(
    username: manager ? 'manager' : 'creator',
    displayName: 'User',
    mustChangePassword: false,
    role: manager ? 'PROCESS_MANAGER' : 'STYLE_CONFIGURATOR',
  );

  @override
  Future<Map<String, Object?>> request(
    String token,
    String path, {
    String method = 'GET',
    Map<String, Object?>? body,
  }) async {
    if (path == 'lots/lot-1/dispatch') {
      dispatchCalls++;
      dispatchMethod = method;
      dispatchBody = body;
      if (dispatchFailure case final failure?) throw failure;
      final result = dispatchGate == null
          ? receipt
          : await dispatchGate!.future;
      status = 'DISPATCHED';
      notified = true;
      return result;
    }
    if (path.startsWith('styles/style-1/lots?')) {
      return {
        'items': [
          {
            'id': 'lot-1',
            'lot_number': 'LOT-01',
            'quantity': 100,
            'status': status,
            'current_route_sequence': sequence,
            'current_location_type': linked ? 'TROLLEY' : 'PROCESS_AREA',
            'trolley_id': linked ? 'trolley-1' : null,
            'trolley_code': linked ? 'T-01' : null,
          },
        ],
        'totalElements': 1,
      };
    }
    if (path.startsWith('notifications?')) {
      inboxReads++;
      return {
        'items': [
          if (notified)
            {
              'id': 'notification-1',
              'event_type': 'INCOMING_LOT',
              'payload': receipt,
            },
        ],
        'totalElements': notified ? 1 : 0,
      };
    }
    if (path == 'lots/lot-1') return {'id': 'lot-1', 'status': status};
    return super.request(token, path, method: method, body: body);
  }
}

Future<AuthController> mountLots(WidgetTester tester, DispatchApi api) async {
  tester.view.physicalSize = const Size(390, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final auth = AuthController(api: api, store: MemorySessionStore());
  await auth.signIn('creator', 'secret');
  await tester.pumpWidget(
    TestApp(
      home: ProductionWorkspace(
        auth: auth,
        client: AuthenticatedApiClient(transport: api, session: auth),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text('View lots'));
  await tester.pumpAndSettle();
  if (api.linked) {
    await tester.tap(find.widgetWithText(ChoiceChip, 'Linked'));
    await tester.pumpAndSettle();
  }
  return auth;
}

void main() {
  testWidgets(
    'dispatched Style Configurator lots stay hidden after refresh and reopening',
    (tester) async {
      final api = DispatchApi();
      final auth = await mountLots(tester, api);
      await tester.tap(find.text('Dispatch'));
      await tester.pumpAndSettle();
      expect(find.text('LOT-01'), findsNothing);
      api.linked = false;
      await tester.tap(find.byTooltip('Refresh'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, 'Unlinked'));
      await tester.pumpAndSettle();
      expect(find.text('LOT-01'), findsNothing);
      await tester.tap(find.byTooltip('Back to styles'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('View lots'));
      await tester.pumpAndSettle();
      expect(find.text('LOT-01'), findsNothing);
      await tester.tap(find.widgetWithText(ChoiceChip, 'Linked'));
      await tester.pumpAndSettle();
      expect(find.text('LOT-01'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      auth.dispose();
    },
  );

  testWidgets(
    'manager inbox picks up a new dispatch and pauses polling in background',
    (tester) async {
      final api = DispatchApi()..manager = true;
      final auth = AuthController(api: api, store: MemorySessionStore());
      await auth.signIn('manager', 'secret');
      await tester.pumpWidget(
        NwPadApp(
          authController: auth,
          resourceClient: AuthenticatedApiClient(transport: api, session: auth),
          nfcService: UnsupportedNfcService(),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('LOT-01'), findsNothing);
      api.notified = true;
      api.status = 'DISPATCHED';
      await tester.pump(const Duration(seconds: 15));
      await tester.pumpAndSettle();
      expect(find.text('LOT-01'), findsOneWidget);
      expect(find.text('Accept'), findsOneWidget);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      final reads = api.inboxReads;
      await tester.pump(const Duration(seconds: 30));
      expect(api.inboxReads, reads);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(api.inboxReads, greaterThan(reads));
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'dispatches once and the manager can view the incoming notification',
    (tester) async {
      final api = DispatchApi();
      final auth = await mountLots(tester, api);
      await tester.tap(find.text('Dispatch'));
      await tester.pumpAndSettle();
      expect(api.dispatchCalls, 1);
      expect(api.dispatchMethod, 'POST');
      expect(api.dispatchBody, isNull);
      expect(find.text('Lot dispatched to STATION-01.'), findsOneWidget);
      expect(find.text('LOT-01'), findsNothing);
      expect(find.text('Dispatch'), findsNothing);
      expect(find.text('Delink'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      auth.dispose();
      // A second session opens the existing manager receiving view.
      api.manager = true;
      final manager = AuthController(api: api, store: MemorySessionStore());
      await manager.signIn('manager', 'secret');
      await tester.pumpWidget(
        NwPadApp(
          authController: manager,
          resourceClient: AuthenticatedApiClient(
            transport: api,
            session: manager,
          ),
          nfcService: UnsupportedNfcService(),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(LotReceivingPage), findsOneWidget);
      expect(find.text('LOT-01'), findsOneWidget);
      expect(find.text('Destination: STATION-01'), findsOneWidget);
      expect(find.text('Accept'), findsOneWidget);
      expect(find.text('Dispatch'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('pending dispatch disables dispatch and delink actions', (
    tester,
  ) async {
    final gate = Completer<Map<String, Object?>>();
    final api = DispatchApi()..dispatchGate = gate;
    final auth = await mountLots(tester, api);
    final dispatchButton = find.widgetWithText(FilledButton, 'Dispatch');
    final dispatch = tester.widget<FilledButton>(dispatchButton).onPressed!;
    dispatch();
    dispatch();
    await tester.pump();
    expect(api.dispatchCalls, 1);
    expect(find.text('Dispatching…'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Dispatching…'),
          )
          .onPressed,
      isNull,
    );
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Delink'))
          .onPressed,
      isNull,
    );
    gate.complete(receipt);
    await tester.pumpAndSettle();
    expect(api.dispatchCalls, 1);
    expect(find.text('LOT-01'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    auth.dispose();
  });

  for (final state in [
    (linked: false, status: 'READY', sequence: 1),
    (linked: true, status: 'AT_STATION', sequence: 1),
    (linked: true, status: 'DISPATCHED', sequence: 1),
    (linked: true, status: 'READY', sequence: 2),
  ]) {
    testWidgets('no dispatch for $state', (tester) async {
      final api = DispatchApi()
        ..linked = state.linked
        ..status = state.status
        ..sequence = state.sequence;
      final auth = await mountLots(tester, api);
      expect(
        find.text('LOT-01'),
        state.status == 'READY' && state.sequence == 1
            ? findsOneWidget
            : findsNothing,
      );
      expect(find.text('Dispatch'), findsNothing);
      expect(api.dispatchCalls, 0);
      await tester.pumpWidget(const SizedBox());
      auth.dispose();
    });
  }

  testWidgets('failed dispatch shows feedback without a false success', (
    tester,
  ) async {
    final api = DispatchApi()
      ..dispatchFailure = const ApiFailure(ApiFailureKind.access, status: 403);
    final auth = await mountLots(tester, api);
    await tester.tap(find.text('Dispatch'));
    await tester.pumpAndSettle();
    expect(
      find.text('You do not have permission to dispatch this lot.'),
      findsOneWidget,
    );
    expect(find.text('Status: Ready'), findsOneWidget);
    expect(api.notified, isFalse);
    expect(api.dispatchCalls, 1);
    await tester.pumpWidget(const SizedBox());
    auth.dispose();
  });

  testWidgets('unconfirmed write reconciles status without retrying dispatch', (
    tester,
  ) async {
    final gate = Completer<Map<String, Object?>>();
    final api = DispatchApi()..dispatchGate = gate;
    final auth = await mountLots(tester, api);
    await tester.tap(find.text('Dispatch'));
    await tester.pump();
    gate.complete({});
    await tester.pumpAndSettle();
    expect(api.dispatchCalls, 1);
    expect(find.text('LOT-01'), findsNothing);
    expect(find.text('Dispatch'), findsNothing);
    expect(
      find.text(
        'Dispatch could not be confirmed. Refresh the list before trying again.',
      ),
      findsOneWidget,
    );
    expect(find.text('Lot dispatched to STATION-01.'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    auth.dispose();
  });
}
