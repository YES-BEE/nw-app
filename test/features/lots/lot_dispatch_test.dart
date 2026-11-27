import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nw_pad/app/app.dart';
import 'package:nw_pad/app/production_workspace.dart';
import 'package:nw_pad/core/network/authenticated_api_client.dart';
import 'package:nw_pad/features/auth/domain/auth_models.dart';
import 'package:nw_pad/features/auth/presentation/auth_controller.dart';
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
  'routeSequence': 1,
};

class DispatchApi extends ProductionApiFake {
  String status = 'READY';
  int sequence = 1;
  bool linked = true;
  bool manager = false;
  bool notified = false;
  int inboxReads = 0;
  int dispatchCalls = 0;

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
    if (path == 'auth/me') {
      return {
        'processAssignments': [
          {
            'processId': 'process-1',
            'stationId': 'station-1',
            'activeOnShift': true,
            'processActive': true,
            'stationActive': true,
          },
        ],
      };
    }
    if (path.startsWith('station-visits/visit-1/processes?')) {
      return {
        'items': [
          {
            'id': 'execution-1',
            'process_id': 'process-1',
            'status': 'PENDING',
            'name': 'Washing',
            'nfc_mode': 'PROCESS',
            'quality': false,
          },
        ],
        'page': 0,
        'size': 20,
        'totalElements': 1,
      };
    }
    if (path == 'lots/lot-1/dispatch') {
      dispatchCalls++;
      throw StateError('Style Configurator must not request dispatch');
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
        'page': 0,
        'size': 20,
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
              'payload': {
                ...receipt,
                'lotStatus': status,
                'currentLocationType': 'TROLLEY',
                'trolleyCode': 'T-01',
                'routeSequence': sequence,
                'processExecutions': [
                  {
                    'id': 'execution-1',
                    'process_id': 'process-1',
                    'name': 'Washing',
                    'status': 'PENDING',
                    'nfc_mode': 'PROCESS',
                    'quality': false,
                  },
                ],
              },
            },
        ],
        'page': 0,
        'size': 20,
        'totalElements': notified ? 1 : 0,
      };
    }
    if (path == 'lots/lot-1') {
      return {
        'id': 'lot-1',
        'status': status,
        'current_route_sequence': sequence,
      };
    }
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
  if (api.status == 'DISPATCHED') {
    await tester.tap(find.widgetWithText(ChoiceChip, 'Linked'));
    await tester.pumpAndSettle();
  }
  return auth;
}

void main() {
  testWidgets('linked READY lots expose neither delink nor dispatch', (
    tester,
  ) async {
    final api = DispatchApi();
    final auth = await mountLots(tester, api);
    expect(find.text('LOT-01'), findsOneWidget);
    expect(find.text('Dispatch'), findsNothing);
    expect(find.widgetWithText(FilledButton, 'Delink'), findsNothing);
    await tester.tap(find.byTooltip('Refresh'));
    await tester.pumpAndSettle();
    expect(find.text('Dispatch'), findsNothing);
    expect(find.widgetWithText(FilledButton, 'Delink'), findsNothing);
    expect(api.dispatchCalls, 0);
    await tester.pumpWidget(const SizedBox());
    auth.dispose();
  });

  testWidgets(
    'initial dispatched lots without a trolley appear in Linked after refresh and reopening',
    (tester) async {
      final api = DispatchApi();
      final auth = await mountLots(tester, api);
      api.status = 'DISPATCHED';
      api.linked = false;
      await tester.tap(find.byTooltip('Refresh'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, 'Unlinked'));
      await tester.pumpAndSettle();
      expect(find.text('LOT-01'), findsNothing);
      await tester.tap(find.widgetWithText(ChoiceChip, 'Linked'));
      await tester.pumpAndSettle();
      expect(find.text('LOT-01'), findsOneWidget);
      await tester.tap(find.byTooltip('Back to styles'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('View lots'));
      await tester.pumpAndSettle();
      expect(find.text('LOT-01'), findsNothing);
      await tester.tap(find.widgetWithText(ChoiceChip, 'Linked'));
      await tester.pumpAndSettle();
      expect(find.text('LOT-01'), findsOneWidget);
      expect(find.text('Dispatch'), findsNothing);
      expect(api.dispatchCalls, 0);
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
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(api.inboxReads, greaterThan(reads));
      await tester.pumpWidget(const SizedBox());
    },
  );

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
        const {'READY', 'DISPATCHED'}.contains(state.status) &&
                state.sequence == 1
            ? findsOneWidget
            : findsNothing,
      );
      expect(find.text('Dispatch'), findsNothing);
      expect(api.dispatchCalls, 0);
      await tester.pumpWidget(const SizedBox());
      auth.dispose();
    });
  }
}
