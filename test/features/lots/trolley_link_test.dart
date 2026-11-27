import '../../support/test_app.dart';
import 'package:nw_pad/core/network/authenticated_api_client.dart';

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nw_pad/app/production_workspace.dart';
import 'package:nw_pad/features/auth/domain/auth_models.dart';
import 'package:nw_pad/features/auth/presentation/auth_controller.dart';
import 'package:nw_pad/features/lots/data/trolley_link_repository.dart';
import 'package:nw_pad/features/lots/domain/lot.dart';
import 'package:nw_pad/features/lots/presentation/widgets/lot_list_item.dart';
import 'package:nw_pad/features/lots/presentation/trolley_scan_sheet.dart';
import 'package:nw_pad/features/nfc/domain/nfc_service.dart';

import '../../support/auth_fakes.dart';
import '../../support/production_api_fake.dart';

class PendingNfc implements NfcService {
  Completer<ScanResult>? pending;
  int scanCalls = 0;
  @override
  Future<NfcStatus> availability() async => NfcStatus.enabled;
  @override
  Future<ScanResult> scan({required String readerMessage}) {
    scanCalls++;
    pending = Completer<ScanResult>();
    return pending!.future;
  }

  void detect(String uid) => pending!.complete(
    ScanResult(identifier: uid, scannedAt: DateTime.utc(2026, 11, 17)),
  );
  @override
  Future<void> cancel() async {
    if (pending != null && !pending!.isCompleted) {
      pending!.completeError(const ScanCancelled());
    }
  }
}

Map<String, Object?> linkedLot() => {
  'id': 'lot-1',
  'lot_number': 'LOT-01',
  'current_route_sequence': 1,
  'quantity': 100,
  'status': 'DISPATCHED',
  'trolley_id': 'trolley-1',
  'trolley_code': 'T-01',
  'current_location_type': 'TROLLEY',
};

class LinkApi extends ProductionApiFake {
  ApiFailure? linkFailure;
  ApiFailure? mappingFailure;
  Map<String, Object?> linkedDetails = linkedLot();
  Completer<Map<String, Object?>>? linkGate;
  int linkCalls = 0;
  bool dispatched = false;
  Map<String, Object?> resolvedTag = {
    'uid': '04:AA:BB:CC',
    'asset_type': 'TROLLEY',
    'trolley_id': 'trolley-1',
  };
  @override
  Future<Map<String, Object?>> request(
    String token,
    String path, {
    String method = 'GET',
    Map<String, Object?>? body,
  }) async {
    if (method == 'POST') {
      expect(path, 'nfc/resolve');
      expect(body, {'uid': '04:AA:BB:CC'});
      if (linkFailure case final failure?) throw failure;
      return resolvedTag;
    }
    if (method == 'PUT') {
      expect(path, 'lots/lot-1/trolley');
      expect(body, {'trolleyId': resolvedTag['trolley_id']});
      linkCalls++;
      if (mappingFailure case final failure?) throw failure;
      final lot = linkGate == null ? linkedDetails : await linkGate!.future;
      linkedDetails = lot;
      dispatched = lot['status'] == 'DISPATCHED';
      return lot;
    }
    if (dispatched && path.startsWith('styles/style-1/lots?')) {
      final matches = Uri.parse(path).queryParameters['status'] == 'DISPATCHED';
      return {
        'items': matches ? [linkedDetails] : [],
        'page': 0,
        'size': 20,
        'totalElements': matches ? 1 : 0,
      };
    }
    return super.request(token, path, method: method, body: body);
  }
}

Future<AuthController> openScanner(
  WidgetTester tester,
  LinkApi api,
  PendingNfc nfc,
) async {
  tester.view.physicalSize = const Size(390, 1800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final auth = AuthController(api: api, store: MemorySessionStore());
  await auth.signIn('creator', 'secret');
  await tester.pumpWidget(
    TestApp(
      home: ProductionWorkspace(
        client: AuthenticatedApiClient(transport: api, session: auth),
        auth: auth,
        nfcService: nfc,
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text('View lots'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Link trolley & dispatch'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
  expect(find.byType(TrolleyScanSheet), findsOneWidget);
  expect(find.text('Link trolley and dispatch LOT-01'), findsOneWidget);
  expect(
    find.ancestor(
      of: find.byType(TrolleyScanSheet),
      matching: find.byType(BottomSheet),
    ),
    findsOneWidget,
  );
  expect(tester.getTopLeft(find.byType(TrolleyScanSheet)).dy, greaterThan(0));
  expect(find.text('Latest scan'), findsNothing);
  expect(find.byTooltip('Close scanner'), findsOneWidget);
  expect(nfc.scanCalls, 1);
  return auth;
}

void main() {
  testWidgets(
    'reassign is hidden after acceptance, on later routes, and without an SC callback',
    (tester) async {
      for (final lot in [
        const Lot(
          id: 'accepted',
          status: 'AT_STATION',
          currentRouteSequence: 1,
        ),
        const Lot(
          id: 'later',
          status: 'DISPATCHED',
          currentRouteSequence: 2,
          trolleyId: 'trolley',
        ),
        const Lot(
          id: 'missing-sequence',
          status: 'DISPATCHED',
          trolleyId: 'trolley',
        ),
      ]) {
        await tester.pumpWidget(
          TestApp(
            home: Scaffold(
              body: LotListItem(lot: lot, onReassign: () {}),
            ),
          ),
        );
        expect(find.text('Reassign trolley'), findsNothing);
      }
      await tester.pumpWidget(
        const TestApp(
          home: Scaffold(
            body: LotListItem(
              lot: Lot(
                id: 'other-role',
                status: 'DISPATCHED',
                currentRouteSequence: 1,
                trolleyId: 'trolley',
              ),
            ),
          ),
        ),
      );
      expect(find.text('Reassign trolley'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'SC reassigns a linked trolley through NFC and keeps Linked selected',
    (tester) async {
      final api = LinkApi();
      final nfc = PendingNfc();
      final auth = await openScanner(tester, api, nfc);
      nfc.detect('04:AA:BB:CC');
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, 'Linked'));
      await tester.pumpAndSettle();
      expect(find.text('Reassign trolley'), findsOneWidget);
      api.resolvedTag['trolley_id'] = 'trolley-2';
      api.linkedDetails = {
        ...linkedLot(),
        'trolley_id': 'trolley-2',
        'trolley_code': 'T-02',
      };
      await tester.tap(find.text('Reassign trolley'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Reassign trolley for LOT-01'), findsOneWidget);
      expect(find.byType(TrolleyScanSheet), findsOneWidget);
      nfc.detect('04:AA:BB:CC');
      await tester.pumpAndSettle();
      expect(api.linkCalls, 2);
      expect(find.byType(TrolleyScanSheet), findsNothing);
      expect(find.text('Trolley reassigned successfully.'), findsOneWidget);
      expect(find.text('T-02'), findsOneWidget);
      expect(find.text('T-01'), findsNothing);
      expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Linked'))
            .selected,
        isTrue,
      );
      await tester.tap(find.byTooltip('Refresh'));
      await tester.pumpAndSettle();
      expect(find.text('T-02'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      auth.dispose();
    },
  );

  testWidgets(
    'reassignment displays an acceptance conflict without replacing the trolley',
    (tester) async {
      final api = LinkApi();
      final nfc = PendingNfc();
      final auth = await openScanner(tester, api, nfc);
      nfc.detect('04:AA:BB:CC');
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, 'Linked'));
      await tester.pumpAndSettle();
      api.mappingFailure = const ApiFailure(
        ApiFailureKind.request,
        status: 409,
        code: 'TROLLEY_MAPPING_NOT_ALLOWED',
        message: 'Lot has already been accepted.',
      );
      await tester.tap(find.text('Reassign trolley'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      nfc.detect('04:AA:BB:CC');
      await tester.pumpAndSettle();
      expect(find.text('Lot has already been accepted.'), findsOneWidget);
      expect(find.byType(TrolleyScanSheet), findsOneWidget);
      expect(find.text('Trolley reassigned successfully.'), findsNothing);
      await tester.tap(find.byTooltip('Close scanner'));
      await tester.pumpAndSettle();
      expect(find.text('T-01'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      auth.dispose();
    },
  );

  testWidgets(
    'automatic dispatch remains in Linked after refresh and reopening',
    (tester) async {
      final api = LinkApi();
      final nfc = PendingNfc();
      final auth = await openScanner(tester, api, nfc);
      nfc.detect('04:AA:BB:CC');
      await tester.pumpAndSettle();
      expect(api.linkCalls, 1);
      expect(find.byType(TrolleyScanSheet), findsNothing);
      expect(find.text('LOT-01'), findsNothing);
      expect(
        find.text('No unlinked lots available for this style.'),
        findsOneWidget,
      );
      expect(
        find.text('Trolley linked and lot dispatched successfully.'),
        findsOneWidget,
      );
      final feedback = tester.widget<SnackBar>(find.byType(SnackBar));
      expect(feedback.backgroundColor, const Color(0xFF15803D));
      expect(feedback.behavior, SnackBarBehavior.fixed);
      expect(feedback.content, isA<Text>());
      await tester.tap(find.widgetWithText(ChoiceChip, 'Linked'));
      await tester.pumpAndSettle();
      expect(find.text('LOT-01'), findsOneWidget);
      expect(find.text('T-01'), findsOneWidget);
      expect(find.text('Trolley: T-01'), findsNothing);
      await tester.tap(find.byTooltip('Refresh'));
      await tester.pumpAndSettle();
      expect(find.text('LOT-01'), findsOneWidget);
      expect(find.text('T-01'), findsOneWidget);
      await tester.tap(find.byTooltip('Back to styles'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('View lots'));
      await tester.pumpAndSettle();
      expect(find.text('LOT-01'), findsNothing);
      await tester.tap(find.widgetWithText(ChoiceChip, 'Linked'));
      await tester.pumpAndSettle();
      expect(find.text('LOT-01'), findsOneWidget);
      expect(api.linkCalls, 1);
      await tester.pumpWidget(const SizedBox());
      auth.dispose();
    },
  );

  for (final entry in {
    'UNKNOWN_NFC': 'No registered tag matches the scanned UID.',
    'NFC_NOT_ASSIGNED': 'This tag has not been assigned to an asset.',
    'NEW_BACKEND_RULE': 'This trolley is unavailable for this lot.',
  }.entries) {
    testWidgets('scanner displays ${entry.key} without returning to lots', (
      tester,
    ) async {
      final api = LinkApi()
        ..linkFailure = ApiFailure(
          ApiFailureKind.request,
          status: 409,
          code: entry.key,
          message: entry.value,
        );
      final nfc = PendingNfc();
      final auth = await openScanner(tester, api, nfc);
      nfc.detect('04:AA:BB:CC');
      await tester.pumpAndSettle();
      expect(find.text(entry.value), findsOneWidget);
      expect(find.byType(TrolleyScanSheet), findsOneWidget);
      expect(api.linkCalls, 0);
      await tester.tap(find.byTooltip('Close scanner'));
      await tester.pumpAndSettle();
      expect(find.text('Trolley: T-01'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      auth.dispose();
    });
  }

  testWidgets('back cancels an NFC read without making a link request', (
    tester,
  ) async {
    final api = LinkApi();
    final nfc = PendingNfc();
    final auth = await openScanner(tester, api, nfc);
    await tester.tap(find.byTooltip('Close scanner'));
    await tester.pumpAndSettle();
    expect(api.linkCalls, 0);
    expect(find.byType(TrolleyScanSheet), findsNothing);
    await tester.pumpWidget(const SizedBox());
    auth.dispose();
  });

  for (final mismatch in [false, true]) {
    testWidgets(
      mismatch ? 'different UID never links' : 'non-trolley tag never links',
      (tester) async {
        final api = LinkApi()
          ..resolvedTag = {
            'uid': mismatch ? 'FF:AA:BB:CC' : '04:AA:BB:CC',
            'asset_type': mismatch ? 'TROLLEY' : 'STATION',
            'station_id': 'station-1',
            'trolley_id': mismatch ? 'trolley-1' : null,
          };
        final nfc = PendingNfc();
        final auth = await openScanner(tester, api, nfc);
        nfc.detect('04:AA:BB:CC');
        await tester.pumpAndSettle();
        expect(api.linkCalls, 0);
        expect(
          find.text(
            mismatch
                ? 'Tag not found in the system.'
                : 'Tag is not associated to a trolley.',
          ),
          findsOneWidget,
        );
        await tester.pumpWidget(const SizedBox());
        auth.dispose();
      },
    );
  }

  testWidgets(
    'link request cannot be interrupted or duplicated while pending',
    (tester) async {
      final gate = Completer<Map<String, Object?>>();
      final api = LinkApi()..linkGate = gate;
      final nfc = PendingNfc();
      final auth = await openScanner(tester, api, nfc);
      nfc.detect('04:AA:BB:CC');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(find.byType(TrolleyScanSheet), findsOneWidget);
      expect(api.linkCalls, 1);
      expect(nfc.scanCalls, 1);
      gate.complete(linkedLot());
      await tester.pumpAndSettle();
      expect(find.text('LOT-01'), findsNothing);
      expect(
        find.text('Trolley linked and lot dispatched successfully.'),
        findsOneWidget,
      );
      await tester.pumpWidget(const SizedBox());
      auth.dispose();
    },
  );

  test(
    'backend connection failures are not reported as unregistered tags',
    () async {
      final repository = TrolleyLinkRepository(
        (_, _, _) async => throw const ApiFailure(ApiFailureKind.network),
      );
      await expectLater(
        repository.link(lotId: 'lot-1', uid: '04:AA:BB:CC'),
        throwsA(
          isA<ApiFailure>().having(
            (failure) => failure.kind,
            'kind',
            ApiFailureKind.network,
          ),
        ),
      );
    },
  );
}
