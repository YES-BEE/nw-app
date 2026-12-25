import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nw_pad/app/app.dart';
import 'package:nw_pad/app/app_settings.dart';
import 'package:nw_pad/app/app_theme.dart';
import 'package:nw_pad/core/network/authenticated_api_client.dart';
import 'package:nw_pad/core/network/api_failure.dart';
import 'package:nw_pad/features/auth/presentation/auth_controller.dart';
import 'package:nw_pad/features/lots/presentation/widgets/incoming_lot_card.dart';
import 'package:nw_pad/features/lots/presentation/widgets/lot_card_frame.dart';
import 'package:nw_pad/features/lots/presentation/widgets/lot_location_field.dart';
import 'package:nw_pad/features/lots/presentation/widgets/process_manager_dispatch_card.dart';
import 'package:nw_pad/features/lots/presentation/widgets/process_quality_sheet.dart';
import 'package:nw_pad/features/nfc/domain/nfc_service.dart';
import '../../support/auth_fakes.dart';
import '../../support/nfc_fakes.dart';
import '../../support/receiving_api_fake.dart';

class ControlledNfc implements NfcService {
  Completer<ScanResult>? pending;
  int scans = 0;
  @override
  Future<NfcStatus> availability() async => NfcStatus.enabled;
  @override
  Future<ScanResult> scan({required String readerMessage}) {
    scans++;
    pending = Completer<ScanResult>();
    return pending!.future;
  }

  void detect(String uid) =>
      pending!.complete(ScanResult(identifier: uid, scannedAt: DateTime.now()));
  @override
  Future<void> cancel() async {
    if (pending != null && !pending!.isCompleted) {
      pending!.completeError(const ScanCancelled());
    }
  }
}

Future<void> mount(
  WidgetTester tester,
  ReceivingApiFake api, {
  NfcService? nfc,
  bool readyToDispatch = false,
  // Existing workflow scenarios continue to exercise the optional pause flow.
  bool enableLotPause = true,
}) async {
  tester.view.physicalSize = const Size(390, 1100);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final auth = AuthController(api: api, store: MemorySessionStore());
  await auth.signIn('manager', 'secret');
  await tester.pumpWidget(
    NwPadApp(
      settings: AppSettings(enableLotPause: enableLotPause),
      authController: auth,
      resourceClient: AuthenticatedApiClient(transport: api, session: auth),
      nfcService: nfc ?? UnsupportedNfcService(),
    ),
  );
  await tester.pumpAndSettle();
  if (readyToDispatch) await selectReady(tester);
}

Future<void> selectReady(WidgetTester tester) async {
  await selectManagerFilter(tester, 'Ready For Dispatch');
}

Future<void> selectManagerFilter(WidgetTester tester, String label) async {
  final chip = find.widgetWithText(ChoiceChip, label);
  await tester.ensureVisible(chip);
  await tester.pumpAndSettle();
  await tester.tap(chip);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'cancelled manager lots remain visible without operational actions',
    (tester) async {
      final api = ReceivingApiFake(count: 1)
        ..lotStatuses['lot-0'] = 'CANCELLED';
      api.processRows.first['status'] = 'SUSPENDED';
      (api.records.first['payload']
              as Map<String, Object?>)['cancellationReason'] =
          'Customer order withdrawn';
      await mount(tester, api);
      expect(find.text('LOT-0'), findsOneWidget);
      expect(find.textContaining('Customer order withdrawn'), findsOneWidget);
      for (final action in [
        'Accept',
        'Start',
        'Resume process',
        'Complete',
        'Dispatch',
        'Link trolley',
        'Retrieve to trolley',
      ]) {
        expect(find.widgetWithText(FilledButton, action), findsNothing);
      }
      await selectManagerFilter(tester, 'Cancelled');
      expect(
        api.requests.lastWhere(
          (request) => request.startsWith('GET notifications?'),
        ),
        'GET notifications?page=0&size=20&status=CANCELLED',
      );
      expect(find.text('LOT-0'), findsOneWidget);
      api.lotStatuses['lot-0'] = 'AT_STATION';
      api.processRows.first['status'] = 'PENDING';
      await selectManagerFilter(tester, 'All');
      expect(find.text('Start'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );

  for (final enabled in [false, true]) {
    testWidgets('Pause visibility follows enableLotPause=$enabled', (
      tester,
    ) async {
      final api = ReceivingApiFake(count: 1)
        ..lotStatuses['lot-0'] = 'IN_PROCESS';
      api.processRows.first['status'] = 'IN_PROGRESS';
      await mount(tester, api, enableLotPause: enabled);
      expect(find.text('Pause'), enabled ? findsOneWidget : findsNothing);
      expect(find.text('Complete'), findsOneWidget);
      await tester.tap(find.text('Complete'));
      await tester.pumpAndSettle();
      expect(
        api.requests,
        contains('POST process-executions/execution-1/complete'),
      );
      expect(
        api.requests,
        isNot(contains('POST process-executions/execution-1/pause')),
      );
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('already paused lots can resume with pause disabled', (
    tester,
  ) async {
    final api = ReceivingApiFake(count: 1)..lotStatuses['lot-0'] = 'IN_PROCESS';
    api.processRows.first['status'] = 'PAUSED';
    await mount(tester, api, enableLotPause: false);
    expect(find.text('Welcome, manager'), findsOneWidget);
    expect(find.text('Resume process'), findsOneWidget);
    await tester.tap(find.text('Resume process'));
    await tester.pumpAndSettle();
    expect(find.text('Pause'), findsNothing);
    expect(find.text('Complete'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'Paused filter includes reactivated work and clears after process resume',
    (tester) async {
      final api = ReceivingApiFake(count: 3);
      api.lotStatuses.addAll({
        'lot-0': 'AT_STATION',
        'lot-1': 'IN_PROCESS',
        'lot-2': 'CANCELLED',
      });
      api.processRows.first['status'] = 'PAUSED';
      api.lotProcessRows['lot-1'] = [
        {...api.processRows.first, 'status': 'IN_PROGRESS'},
      ];
      api.lotProcessRows['lot-2'] = [
        {...api.processRows.first, 'status': 'SUSPENDED'},
      ];
      await mount(tester, api, enableLotPause: false);
      await selectManagerFilter(tester, 'Paused');
      expect(
        api.requests,
        contains(
          'GET notifications?page=0&size=20&status=AT_STATION%2CIN_PROCESS%2CIN_STORAGE%2CAT_QC&processStatus=PAUSED',
        ),
      );
      expect(find.text('LOT-0'), findsOneWidget);
      expect(find.text('LOT-1'), findsNothing);
      expect(find.text('LOT-2'), findsNothing);
      await tester.ensureVisible(find.text('Resume process'));
      await tester.tap(find.text('Resume process'));
      await tester.pumpAndSettle();
      expect(find.text('LOT-0'), findsNothing);
      expect(find.text('No lots available in this filter.'), findsOneWidget);
      await selectManagerFilter(tester, 'All');
      expect(find.text('LOT-0'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('bell counts loaded lot cards instead of the backend total', (
    tester,
  ) async {
    final api = ReceivingApiFake(count: 125);
    await mount(tester, api);
    expect(find.byTooltip('Notifications (20)'), findsOneWidget);
    expect(find.text('99+'), findsNothing);
    expect(
      api.requests,
      isNot(contains('GET notifications?page=1&size=20$activeStatusQuery')),
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Search lots, styles or trolleys'),
      'LOT-124',
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Notifications (1)'), findsOneWidget);
    expect(find.text('99+'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('each active status chip sends its exact backend status', (
    tester,
  ) async {
    final states = {
      'Awaiting acceptance': 'DISPATCHED',
      'Ready to start': 'AT_STATION',
      'In progress': 'IN_PROCESS',
      'In Storage': 'IN_STORAGE',
      'At QC': 'AT_QC',
      'Ready For Dispatch': 'READY_FOR_DISPATCH',
    };
    final api = ReceivingApiFake(count: 8);
    for (final (index, status) in [
      ...states.values,
      'COMPLETED',
      'CANCELLED',
    ].indexed) {
      api.lotStatuses['lot-$index'] = status;
      if (status == 'IN_STORAGE') api.lotLocations['lot-$index'] = 'storage-1';
    }
    await mount(tester, api);
    expect(find.byTooltip('Notifications (7)'), findsOneWidget);
    for (final (index, entry) in states.entries.indexed) {
      await selectManagerFilter(tester, entry.key);
      expect(
        api.requests
            .where((request) => request.startsWith('GET notifications?'))
            .last,
        'GET notifications?page=0&size=20&status=${entry.value}',
      );
      expect(find.text('LOT-$index'), findsOneWidget);
      expect(find.byTooltip('Notifications (1)'), findsOneWidget);
    }
    await selectManagerFilter(tester, 'All');
    expect(find.byTooltip('Notifications (7)'), findsOneWidget);
    expect(find.text('LOT-6'), findsNothing);
    await selectManagerFilter(tester, 'Cancelled');
    expect(find.text('LOT-7'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('manager search uses backend query across filters and clears', (
    tester,
  ) async {
    final api = ReceivingApiFake(count: 3)
      ..lotStatuses['lot-1'] = 'READY_FOR_DISPATCH';
    for (final row in api.records.take(2)) {
      (row['payload'] as Map<String, Object?>)['styleNumber'] = 'Denim & blue';
    }
    await mount(tester, api);
    final search = find.widgetWithText(
      TextField,
      'Search lots, styles or trolleys',
    );
    expect(search, findsOneWidget);
    await tester.enterText(search, ' denim & blue ');
    await tester.pump(const Duration(milliseconds: 100));
    expect(
      find.descendant(
        of: search,
        matching: find.byType(CircularProgressIndicator),
      ),
      findsOneWidget,
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(
      api.requests,
      contains(
        'GET notifications?page=0&size=20&search=denim+%26+blue$activeStatusQuery',
      ),
    );
    expect(find.text('LOT-0'), findsOneWidget);
    expect(find.text('LOT-2'), findsNothing);
    await selectReady(tester);
    expect(find.text('LOT-1'), findsOneWidget);
    expect(find.text('LOT-0'), findsNothing);
    await tester.tap(find.byTooltip('Refresh'));
    await tester.pumpAndSettle();
    expect(
      api.requests.last,
      'GET notifications?page=0&size=20&search=denim+%26+blue&status=READY_FOR_DISPATCH',
    );
    expect(tester.widget<TextField>(search).controller!.text, ' denim & blue ');
    await tester.tap(find.byTooltip('Clear search'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(
      api.requests.last,
      'GET notifications?page=0&size=20&status=READY_FOR_DISPATCH',
    );
    expect(
      tester
          .widget<ChoiceChip>(
            find.widgetWithText(ChoiceChip, 'Ready For Dispatch'),
          )
          .selected,
      isTrue,
    );
    expect(tester.widget<TextField>(search).controller!.text, isEmpty);
    await tester.enterText(search, 'no-matches');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(
      find.text('No lots match your search in this filter.'),
      findsOneWidget,
    );
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'manager status chips fetch their own work queue from the backend',
    (tester) async {
      final api = ReceivingApiFake(count: 3)
        ..lotStatuses['lot-1'] = 'AT_STATION'
        ..lotStatuses['lot-2'] = 'READY_FOR_DISPATCH';
      await mount(tester, api);
      expect(find.text('My lots'), findsOneWidget);
      expect(find.text('LOT-0'), findsOneWidget);
      expect(find.text('LOT-1'), findsOneWidget);
      expect(find.text('LOT-2'), findsOneWidget);
      expect(find.text('Start'), findsOneWidget);
      expect(find.byTooltip('Notifications (3)'), findsOneWidget);
      final requests = api.requests.length;
      await selectReady(tester);
      expect(find.text('LOT-0'), findsNothing);
      expect(find.text('LOT-1'), findsNothing);
      expect(find.text('LOT-2'), findsOneWidget);
      expect(find.text('Link trolley'), findsOneWidget);
      expect(find.byTooltip('Notifications (1)'), findsOneWidget);
      expect(api.requests.length, greaterThan(requests));
      expect(
        api.requests.last,
        'GET notifications?page=0&size=20&status=READY_FOR_DISPATCH',
      );
      await tester.tap(find.byTooltip('Refresh'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<ChoiceChip>(
              find.widgetWithText(ChoiceChip, 'Ready For Dispatch'),
            )
            .selected,
        isTrue,
      );
      await selectManagerFilter(tester, 'Ready to start');
      expect(find.text('LOT-1'), findsOneWidget);
      expect(find.text('LOT-2'), findsNothing);
      await selectManagerFilter(tester, 'Awaiting acceptance');
      expect(find.text('LOT-0'), findsOneWidget);
      expect(find.text('LOT-1'), findsNothing);
      expect(
        api.requests.last,
        'GET notifications?page=0&size=20&status=DISPATCHED',
      );
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'ready filter fetches a fresh filtered page instead of walking incoming pages',
    (tester) async {
      final api = ReceivingApiFake(count: 25);
      for (var index = 20; index < 25; index++) {
        api.lotStatuses['lot-$index'] = 'READY_FOR_DISPATCH';
      }
      await mount(tester, api);
      expect(
        api.requests,
        isNot(contains('GET notifications?page=1&size=20$activeStatusQuery')),
      );
      await selectReady(tester);
      expect(
        api.requests.last,
        'GET notifications?page=0&size=20&status=READY_FOR_DISPATCH',
      );
      expect(
        api.requests,
        isNot(contains('GET notifications?page=1&size=20$activeStatusQuery')),
      );
      expect(find.text('LOT-20'), findsOneWidget);
      expect(find.text('LOT-0'), findsNothing);
      expect(find.text('No lots ready to dispatch.'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      await mount(tester, ReceivingApiFake(count: 1));
      await selectReady(tester);
      expect(find.text('No lots ready to dispatch.'), findsOneWidget);
      expect(find.byTooltip('Notifications (0)'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('QC Complete stays above navigation and the keyboard', (
    tester,
  ) async {
    final api = ReceivingApiFake(count: 1)
      ..lotStatuses['lot-0'] = 'AT_QC'
      ..finalQuality = true;
    api.processRows.first.addAll({'quality': true, 'status': 'IN_PROGRESS'});
    await mount(tester, api);
    tester.view.physicalSize = const Size(390, 700);
    tester.view.viewPadding = const FakeViewPadding(bottom: 24);
    tester.view.padding = const FakeViewPadding(bottom: 24);
    addTearDown(tester.view.resetViewPadding);
    addTearDown(tester.view.resetPadding);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Complete'));
    await tester.pumpAndSettle();
    final complete = find.descendant(
      of: find.byType(ProcessQualitySheet),
      matching: find.widgetWithText(FilledButton, 'Complete'),
    );
    expect(tester.getBottomRight(complete).dy, lessThanOrEqualTo(676));
    await tester.tap(find.widgetWithText(TextField, 'Passed quantity'));
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    tester.view.padding = const FakeViewPadding();
    await tester.pumpAndSettle();
    expect(tester.getBottomRight(complete).dy, lessThanOrEqualTo(400));
    expect(complete.hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('missing location is displayed as a dash', (tester) async {
    final api = ReceivingApiFake(count: 1);
    api.omittedPayloadFields['lot-0'] = {
      'currentLocationType',
      'currentLocationId',
    };
    await mount(tester, api);
    expect(
      find.descendant(
        of: find.byType(LotLocationField),
        matching: find.text('—'),
      ),
      findsOneWidget,
    );
    expect(find.text('Not provided'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'QC sheet preserves entered values and backend errors for retry',
    (tester) async {
      final api = ReceivingApiFake(count: 1)
        ..lotStatuses['lot-0'] = 'AT_QC'
        ..finalQuality = true;
      api.processRows.first.addAll({'quality': true, 'status': 'IN_PROGRESS'});
      await mount(tester, api);
      await tester.tap(find.widgetWithText(FilledButton, 'Complete'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Passed quantity'),
        '23',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Rejected quantity'),
        '2',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Remarks'),
        'Checked',
      );
      api.failurePath = 'process-executions/execution-1/complete';
      api.scanFailure = const ApiFailure(
        ApiFailureKind.request,
        message: 'QC result needs verification',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Complete').last);
      await tester.pumpAndSettle();
      expect(find.byType(ProcessQualitySheet), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(ProcessQualitySheet),
          matching: find.text('QC result needs verification'),
        ),
        findsOneWidget,
      );
      expect(
        tester
            .widget<TextField>(
              find.widgetWithText(TextField, 'Passed quantity'),
            )
            .controller!
            .text,
        '23',
      );
      api.failurePath = null;
      api.scanFailure = null;
      await tester.tap(find.widgetWithText(FilledButton, 'Complete').last);
      await tester.pumpAndSettle();
      expect(find.byType(ProcessQualitySheet), findsNothing);
      expect(find.text('LOT-0'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'backend machine location survives refresh and reopening without a scan',
    (tester) async {
      final api = ReceivingApiFake(count: 1)
        ..lotStatuses['lot-0'] = 'IN_PROCESS';
      api.processRows.first.addAll({
        'status': 'IN_PROGRESS',
        'nfc_mode': 'DEVICES',
      });
      final payload = api.records.first['payload'] as Map<String, Object?>;
      payload.addAll({
        'currentMachineId': 'machine-1',
        'currentMachineName': 'Persistent washer',
        'currentProcessName': 'Washing',
      });
      final nfc = ControlledNfc();
      await mount(tester, api, nfc: nfc);
      Finder location(String name) => find.descendant(
        of: find.byType(LotLocationField),
        matching: find.text(name),
      );
      expect(location('Persistent washer'), findsOneWidget);
      payload.addAll({
        'currentMachineId': 'machine-2',
        'currentMachineName': 'Replacement washer',
      });
      await tester.tap(find.byTooltip('Refresh'));
      await tester.pumpAndSettle();
      expect(location('Replacement washer'), findsOneWidget);
      expect(location('Persistent washer'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      await mount(tester, api, nfc: nfc);
      expect(location('Replacement washer'), findsOneWidget);
      expect(nfc.scans, 0);
      payload.addAll({'currentMachineId': null, 'currentMachineName': null});
      await tester.tap(find.byTooltip('Refresh'));
      await tester.pumpAndSettle();
      expect(location('Replacement washer'), findsNothing);
      expect(location('Washing'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('incoming lot with backend epoch timestamp shows Accept', (
    tester,
  ) async {
    final api = ReceivingApiFake(count: 1);
    (api.records.first['payload'] as Map<String, Object?>).addAll({
      'createdAt': 1795699988155,
      'completedAt': null,
    });
    await mount(tester, api);
    expect(find.text('LOT-0'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Accept'), findsOneWidget);
    expect(find.byTooltip('Notifications (1)'), findsOneWidget);
    expect(
      api.requests.where((request) => request.startsWith('GET lots/')),
      isEmpty,
    );
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'only own active process cards show verified notification metadata',
    (tester) async {
      final api = ReceivingApiFake(count: 3);
      (api.records[0]['payload'] as Map<String, Object?>).addAll({
        'destinationStationName': 'Washing station',
        'progressPercent': 35,
        'currentProcessName': 'Washing',
        'nextProcessName': 'Drying',
      });
      api.lotProcessRows['lot-1'] = [
        {
          'id': 'other-execution',
          'process_id': 'other-process',
          'status': 'PENDING',
        },
      ];
      api.lotRouteSequences['lot-2'] = 2;
      await mount(tester, api);
      expect(find.text('LOT-0'), findsOneWidget);
      expect(find.text('LOT-1'), findsNothing);
      expect(find.text('LOT-2'), findsNothing);
      expect(find.text('100 kg'), findsOneWidget);
      expect(find.text('Destination station: Washing station'), findsNothing);
      expect(find.text('35% complete'), findsNothing);
      expect(find.textContaining('Status:'), findsNothing);
      expect(find.text('Current process'), findsOneWidget);
      expect(find.text('Next process'), findsOneWidget);
      expect(find.text('Drying'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('Current process')).dy,
        closeTo(tester.getTopLeft(find.text('Next process')).dy, 0.1),
      );
      expect(
        tester.getTopLeft(find.text('Next process')).dx,
        greaterThan(tester.getTopLeft(find.text('Current process')).dx),
      );
      expect(find.byTooltip('Notifications (1)'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'dispatched work stays hidden after reopening the manager screen',
    (tester) async {
      final api = ReceivingApiFake(count: 1)
        ..lotStatuses['lot-0'] = 'READY_FOR_DISPATCH'
        ..lotTrolleys['lot-0'] = 'trolley-1';
      await mount(tester, api, readyToDispatch: true);
      await tester.tap(find.widgetWithText(FilledButton, 'Dispatch'));
      await tester.pumpAndSettle();
      expect(find.text('LOT-0'), findsNothing);
      expect(find.byTooltip('Notifications (0)'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await mount(tester, api);
      expect(find.text('LOT-0'), findsNothing);
      expect(find.byTooltip('Notifications (0)'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'a later valid return visit is not suppressed by an earlier dispatch',
    (tester) async {
      final api = ReceivingApiFake(count: 1)
        ..lotStatuses['lot-0'] = 'READY_FOR_DISPATCH'
        ..lotTrolleys['lot-0'] = 'trolley-1';
      await mount(tester, api, readyToDispatch: true);
      await tester.tap(find.widgetWithText(FilledButton, 'Dispatch'));
      await tester.pumpAndSettle();
      api.records.insert(0, {
        'id': 'notice-new',
        'payload': <String, Object?>{
          'lotId': 'lot-0',
          'lotNumber': 'LOT-0',
          'visitId': 'visit-new',
          'destinationStationId': 'station-1',
          'destinationStation': 'STATION-01',
          'routeSequence': 2,
        },
      });
      api.lotStationIds['lot-0'] = 'station-1';
      api.lotVisitIds['lot-0'] = 'visit-new';
      await tester.pump(const Duration(seconds: 15));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, 'Awaiting acceptance'));
      await tester.pumpAndSettle();
      expect(find.text('LOT-0'), findsOneWidget);
      expect(find.text('Accept'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'infinite scrolling passes a page containing only out-of-scope lots',
    (tester) async {
      final api = ReceivingApiFake(count: 25);
      for (final row in api.records.take(20)) {
        api.lotStationIds[(row['payload'] as Map<String, Object?>)['lotId']
                as String] =
            'other-station';
      }
      await mount(tester, api);
      expect(
        api.requests,
        contains('GET notifications?page=1&size=20$activeStatusQuery'),
      );
      expect(find.text('LOT-20'), findsOneWidget);
      expect(find.byTooltip('Notifications (5)'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );
  for (final status in [
    'DISPATCHED',
    'AT_STATION',
    'IN_STORAGE',
    'READY_FOR_DISPATCH',
  ]) {
    testWidgets('$status lot card highlights its current backend location', (
      tester,
    ) async {
      final api = ReceivingApiFake(count: 1)..lotStatuses['lot-0'] = status;
      if (status == 'IN_STORAGE') api.lotLocations['lot-0'] = 'storage-1';
      if (status == 'READY_FOR_DISPATCH') {
        api.lotTrolleys['lot-0'] = 'trolley-1';
      }
      await mount(tester, api, readyToDispatch: status == 'READY_FOR_DISPATCH');
      expect(find.byType(LotLocationField), findsOneWidget);
      expect(find.byIcon(Icons.location_on_outlined), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(LotLocationField),
          matching: find.text(
            status == 'IN_STORAGE'
                ? 'Storage Unit SU-001'
                : status == 'READY_FOR_DISPATCH'
                ? 'Trolley 01'
                : status == 'AT_STATION'
                ? 'Washing'
                : 'Process Area',
          ),
        ),
        findsOneWidget,
      );
      expect(find.text('Current location'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
  }

  for (final mode in ['PROCESS', 'DEVICES']) {
    testWidgets('$mode placement is reused to start without a second scan', (
      tester,
    ) async {
      final api = ReceivingApiFake(count: 1)
        ..tagOverride = {
          'asset_type': mode == 'PROCESS' ? 'PROCESS' : 'MACHINE',
          'process_id': 'process-1',
          'uid': 'placement-uid',
          if (mode == 'DEVICES') ...{
            'machine_id': 'machine-1',
            'machine_name': 'Washer 01',
          },
        };
      api.processRows.first['nfc_mode'] = mode;
      final nfc = ControlledNfc();
      await mount(tester, api, nfc: nfc);
      await tester.tap(find.text('Accept'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      nfc.detect('placement-uid');
      await tester.pumpAndSettle();
      expect(nfc.scans, 1);
      if (mode == 'DEVICES') {
        expect(
          find.descendant(
            of: find.byType(LotLocationField),
            matching: find.text('Washer 01'),
          ),
          findsOneWidget,
        );
      }
      await tester.pumpAndSettle();
      await tester.tap(find.text('Start'));
      await tester.pumpAndSettle();
      expect(nfc.scans, 1);
      expect(
        api.processBody,
        mode == 'PROCESS'
            ? {'processNfcUid': 'placement-uid'}
            : {
                'machineNfcUids': ['placement-uid'],
              },
      );
      expect(find.text('Pause'), findsOneWidget);
      if (mode == 'DEVICES') {
        expect(
          find.descendant(
            of: find.byType(LotLocationField),
            matching: find.text('Washer 01'),
          ),
          findsOneWidget,
        );
        await tester.tap(find.text('Pause'));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Refresh'));
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: find.byType(LotLocationField),
            matching: find.text('Washer 01'),
          ),
          findsOneWidget,
        );
        await tester.tap(find.text('Resume process'));
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: find.byType(LotLocationField),
            matching: find.text('Washer 01'),
          ),
          findsOneWidget,
        );
        expect(
          api.requests.where((request) => request == 'POST nfc/resolve').length,
          1,
        );
        await tester.tap(find.text('Complete'));
        await tester.pumpAndSettle();
        expect(find.text('Washer 01'), findsNothing);
      }
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets(
    'a process placement still needs the device scan required by device mode',
    (tester) async {
      final api = ReceivingApiFake(count: 1)
        ..tagOverride = {'asset_type': 'PROCESS', 'process_id': 'process-1'};
      api.processRows.first['nfc_mode'] = 'DEVICES';
      final nfc = ControlledNfc();
      await mount(tester, api, nfc: nfc);
      await tester.tap(find.text('Accept'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      nfc.detect('process-uid');
      await tester.pumpAndSettle();
      await tester.pumpAndSettle();
      api.tagOverride = {
        'asset_type': 'MACHINE',
        'process_id': 'process-1',
        'machine_id': 'machine-1',
        'machine_name': 'Washer from device scan',
      };
      await tester.tap(find.text('Start'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(nfc.scans, 2);
      expect(api.processBody, isNull);
      nfc.detect('required-device');
      await tester.pumpAndSettle();
      expect(api.processBody, {
        'machineNfcUids': ['required-device'],
      });
      expect(
        find.descendant(
          of: find.byType(LotLocationField),
          matching: find.text('Washer from device scan'),
        ),
        findsOneWidget,
      );
      await tester.tap(find.byTooltip('Refresh'));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(LotLocationField),
          matching: find.text('Washer from device scan'),
        ),
        findsOneWidget,
      );
      await tester.pumpWidget(const SizedBox());
    },
  );

  for (final mode in ['PROCESS', 'DEVICES']) {
    testWidgets(
      '$mode failed Start retains placement scan through refresh and filters',
      (tester) async {
        final api = ReceivingApiFake(count: 1)
          ..tagOverride = {
            'asset_type': mode == 'PROCESS' ? 'PROCESS' : 'MACHINE',
            'process_id': 'process-1',
            if (mode == 'DEVICES') 'machine_id': 'machine-1',
          };
        api.processRows.first['nfc_mode'] = mode;
        final nfc = ControlledNfc();
        await mount(tester, api, nfc: nfc);
        await tester.tap(find.text('Accept'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        nfc.detect('accepted-tag');
        await tester.pumpAndSettle();
        api.failurePath = 'process-executions/execution-1/start';
        api.scanFailure = const ApiFailure(
          ApiFailureKind.request,
          status: 409,
          message: 'Device temporarily unavailable',
        );
        await tester.tap(find.text('Start'));
        await tester.pumpAndSettle();
        expect(nfc.scans, 1);
        expect(find.text('Device temporarily unavailable'), findsOneWidget);
        api.failurePath = null;
        await tester.tap(find.byTooltip('Refresh'));
        await tester.pumpAndSettle();
        await selectManagerFilter(tester, 'Awaiting acceptance');
        expect(find.text('Start'), findsNothing);
        await selectManagerFilter(tester, 'Ready to start');
        await tester.tap(find.text('Start'));
        await tester.pumpAndSettle();
        expect(nfc.scans, 1);
        expect(
          api.requests
              .where(
                (request) =>
                    request == 'POST process-executions/execution-1/start',
              )
              .length,
          2,
        );
        expect(
          api.processBody,
          mode == 'PROCESS'
              ? {'processNfcUid': 'accepted-tag'}
              : {
                  'machineNfcUids': ['accepted-tag'],
                },
        );
        expect(
          find.text('Pause'),
          findsNothing,
        ); // Removed by the pending-only filter.
        // If this execution becomes pending again, the successful Start's scan is spent.
        api.processRows.first['status'] = 'PENDING';
        api.lotStatuses['lot-0'] = 'AT_STATION';
        await tester.tap(find.byTooltip('Refresh'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Start'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(nfc.scans, 2);
        await tester.pumpWidget(const SizedBox());
      },
    );
  }

  for (final rescan in [true, false]) {
    testWidgets(
      rescan
          ? 'rejected saved machine scan can be replaced with another device'
          : 'network failure retries the saved device without another scan',
      (tester) async {
        final api = ReceivingApiFake(count: 1)
          ..tagOverride = {
            'asset_type': 'MACHINE',
            'process_id': 'process-1',
            'machine_id': 'machine-1',
            'machine_name': 'Washer 01',
          };
        api.processRows.first['nfc_mode'] = 'DEVICES';
        final nfc = ControlledNfc();
        await mount(tester, api, nfc: nfc);
        await tester.tap(find.text('Accept'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        nfc.detect('machine-1-tag');
        await tester.pumpAndSettle();
        api.failurePath = 'process-executions/execution-1/start';
        api.scanFailure = rescan
            ? const ApiFailure(
                ApiFailureKind.request,
                status: 409,
                code: 'MACHINE_UNAVAILABLE',
                message: 'Machine is already in use',
              )
            : const ApiFailure(
                ApiFailureKind.network,
                message: 'Request timed out',
              );
        await tester.tap(find.text('Start'));
        await tester.pumpAndSettle();
        expect(nfc.scans, 1);
        expect(find.text(api.scanFailure!.message!), findsOneWidget);
        expect(find.text('Scan again'), findsOneWidget);
        expect(find.text('Retry'), findsOneWidget);
        api.failurePath = null;
        if (rescan) {
          api.tagOverride = {
            'asset_type': 'MACHINE',
            'process_id': 'process-1',
            'machine_id': 'machine-2',
            'machine_name': 'Washer 02',
          };
          await tester.tap(find.text('Scan again'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 500));
          expect(nfc.scans, 2);
          nfc.detect('machine-2-tag');
        } else {
          await tester.tap(find.text('Retry'));
        }
        await tester.pumpAndSettle();
        expect(api.processBody, {
          'machineNfcUids': [rescan ? 'machine-2-tag' : 'machine-1-tag'],
        });
        expect(find.text('Pause'), findsOneWidget);
        expect(find.text('Scan again'), findsNothing);
        expect(nfc.scans, rescan ? 2 : 1);
        if (rescan) {
          expect(find.text('Washer 02'), findsOneWidget);
          expect(find.text('Washer 01'), findsNothing);
        }
        await tester.pumpWidget(const SizedBox());
      },
    );
  }

  testWidgets('moving into storage invalidates the previous placement scan', (
    tester,
  ) async {
    final api = ReceivingApiFake(count: 1)
      ..tagOverride = {'asset_type': 'PROCESS', 'process_id': 'process-1'};
    final nfc = ControlledNfc();
    await mount(tester, api, nfc: nfc);
    await tester.tap(find.text('Accept'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    nfc.detect('accepted-tag');
    await tester.pumpAndSettle();
    api.lotStatuses['lot-0'] = 'IN_STORAGE';
    api.lotLocations['lot-0'] = 'storage-1';
    await tester.tap(find.byTooltip('Refresh'));
    await tester.pumpAndSettle();
    api.tagOverride = {'asset_type': 'TROLLEY', 'trolley_id': 'trolley-1'};
    await tester.tap(find.text('Retrieve to trolley'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    nfc.detect('trolley-tag');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(nfc.scans, 3);
    expect(api.processBody, isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'received lot can start, pause, resume, complete, link and dispatch',
    (tester) async {
      final api = ReceivingApiFake(count: 1)
        ..lotStatuses['lot-0'] = 'AT_STATION';
      final nfc = ControlledNfc();
      await mount(tester, api, nfc: nfc);
      expect(find.text('LOT-0'), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.text('Washing'), findsWidgets);
      await tester.tap(find.text('Start'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      nfc.detect('process-start-uid');
      await tester.pumpAndSettle();
      expect(api.processBody, {'processNfcUid': 'process-start-uid'});
      expect(find.text('Manage processes'), findsNothing);
      expect(find.byType(BottomSheet), findsNothing);
      expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, 'Pause'))
            .style!
            .backgroundColor!
            .resolve({}),
        const Color(0xFFD97706),
      );
      expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, 'Complete'))
            .style!
            .backgroundColor!
            .resolve({}),
        AppColors.dispatchBackground,
      );
      await tester.tap(find.text('Pause'));
      await tester.pumpAndSettle();
      expect(find.text('Resume process'), findsOneWidget);
      await tester.tap(find.text('Resume process'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Complete'));
      await tester.pumpAndSettle();
      expect(find.text('Manage processes'), findsNothing);
      await tester.pumpAndSettle();
      await selectReady(tester);
      expect(
        find.descendant(
          of: find.byType(ProcessManagerDispatchCard),
          matching: find.text('Ready For Dispatch'),
        ),
        findsOneWidget,
      );
      expect(find.text('Link trolley'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Dispatch'), findsNothing);
      api.tagOverride = {
        'uid': '04:AA:BB',
        'asset_type': 'TROLLEY',
        'trolley_id': 'trolley-1',
      };
      await tester.tap(find.text('Link trolley'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      nfc.detect('04:AA:BB');
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Dispatch'));
      await tester.pumpAndSettle();
      expect(
        api.requests,
        containsAllInOrder([
          'POST process-executions/execution-1/start',
          'GET notifications?page=0&size=20$activeStatusQuery',
          'POST process-executions/execution-1/pause',
          'GET notifications?page=0&size=20$activeStatusQuery',
          'POST process-executions/execution-1/resume',
          'GET notifications?page=0&size=20$activeStatusQuery',
          'POST process-executions/execution-1/complete',
          'GET notifications?page=0&size=20$activeStatusQuery',
          'POST lots/lot-0/trolley-link',
          'POST lots/lot-0/dispatch',
        ]),
      );
      expect(
        api.requests.where(
          (request) => request.startsWith('GET station-visits/'),
        ),
        isEmpty,
      );
      expect(find.text('Lot dispatched to STATION-02.'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'device mode sends one machine UID and preserves the in-process card',
    (tester) async {
      final api = ReceivingApiFake(count: 1)
        ..lotStatuses['lot-0'] = 'AT_STATION'
        ..tagOverride = {
          'asset_type': 'MACHINE',
          'process_id': 'process-1',
          'machine_id': 'machine-1',
          'machine_name': 'Dryer 02',
        };
      api.processRows.first['nfc_mode'] = 'DEVICES';
      final nfc = ControlledNfc();
      await mount(tester, api, nfc: nfc);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Start'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      nfc.detect('device-uid');
      await tester.pumpAndSettle();
      expect(api.processBody, {
        'machineNfcUids': ['device-uid'],
      });
      await tester.pumpAndSettle();
      expect(find.text('LOT-0'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(LotLocationField),
          matching: find.text('Dryer 02'),
        ),
        findsOneWidget,
      );
      expect(find.textContaining('Status:'), findsNothing);
      expect(find.text('Dispatch'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'quality completion sends quantities and remarks then removes the finished lot',
    (tester) async {
      final api = ReceivingApiFake(count: 1)
        ..lotStatuses['lot-0'] = 'AT_QC'
        ..finalQuality = true;
      api.processRows.first.addAll({'quality': true, 'status': 'IN_PROGRESS'});
      await mount(tester, api);
      await tester.pumpAndSettle();
      expect(
        find.widgetWithText(TextField, 'Search lots, styles or trolleys'),
        findsOneWidget,
      );
      expect(find.widgetWithText(TextField, 'Passed quantity'), findsNothing);
      await tester.tap(find.widgetWithText(FilledButton, 'Complete'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Passed quantity'),
        '23',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Rejected quantity'),
        '2',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Remarks'),
        'Checked',
      );
      await tester.ensureVisible(
        find.widgetWithText(FilledButton, 'Complete').last,
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Complete').last);
      await tester.pumpAndSettle();
      expect(api.processBody, {
        'passedQuantity': 23,
        'rejectedQuantity': 2,
        'remarks': 'Checked',
      });
      await tester.pumpAndSettle();
      expect(find.text('LOT-0'), findsNothing);
      expect(find.text('Dispatch'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'stored lot is retrieved to a scanned trolley before process work',
    (tester) async {
      final api = ReceivingApiFake(count: 1)
        ..lotStatuses['lot-0'] = 'IN_STORAGE'
        ..lotLocations['lot-0'] = 'storage-1'
        ..tagOverride = {
          'uid': '04:AA:BB',
          'asset_type': 'TROLLEY',
          'trolley_id': 'trolley-1',
        };
      final nfc = ControlledNfc();
      await mount(tester, api, nfc: nfc);
      await tester.tap(find.text('Retrieve to trolley'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      nfc.detect('04:AA:BB');
      await tester.pumpAndSettle();
      expect(api.requests, contains('POST storage-units/storage-1/retrieve'));
      expect(api.retrievalBody, {'lotId': 'lot-0', 'trolleyId': 'trolley-1'});
      expect(find.textContaining('Status:'), findsNothing);
      expect(find.text('Start'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'device start after storage retrieval displays backend machine location',
    (tester) async {
      final api = ReceivingApiFake(count: 1)
        ..lotStatuses['lot-0'] = 'IN_STORAGE'
        ..lotLocations['lot-0'] = 'storage-1'
        ..tagOverride = {'asset_type': 'TROLLEY', 'trolley_id': 'trolley-1'};
      api.processRows.first['nfc_mode'] = 'DEVICES';
      final nfc = ControlledNfc();
      await mount(tester, api, nfc: nfc);
      await tester.tap(find.text('Retrieve to trolley'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      nfc.detect('trolley');
      await tester.pumpAndSettle();
      expect(find.text('Trolley 01'), findsOneWidget);
      api.tagOverride = {
        'asset_type': 'MACHINE',
        'process_id': 'process-1',
        'machine_id': 'machine-1',
        'machine_name': 'Washer 01',
      };
      await tester.tap(find.text('Start'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      nfc.detect('machine');
      await tester.pumpAndSettle();
      expect(api.processBody, {
        'machineNfcUids': ['machine'],
      });
      expect(find.text('Washer 01'), findsOneWidget);
      expect(find.text('Trolley 01'), findsNothing);
      expect(find.text('Pause'), findsOneWidget);
      await tester.pump(const Duration(seconds: 15));
      await tester.pumpAndSettle();
      expect(find.text('Washer 01'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('process start shows the actual backend NFC validation error', (
    tester,
  ) async {
    final api = ReceivingApiFake(count: 1)
      ..lotStatuses['lot-0'] = 'AT_STATION'
      ..failurePath = 'process-executions/execution-1/start'
      ..scanFailure = const ApiFailure(
        ApiFailureKind.request,
        message: 'Scanned Process NFC does not match the execution',
      );
    final nfc = ControlledNfc();
    await mount(tester, api, nfc: nfc);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    nfc.detect('wrong-process');
    await tester.pumpAndSettle();
    expect(
      find.text('Scanned Process NFC does not match the execution'),
      findsWidgets,
    );
    expect(api.lotStatuses['lot-0'], 'AT_STATION');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'main notification list contains per-lot actions without a separate inbox',
    (tester) async {
      final api = ReceivingApiFake()
        ..lotStatuses['lot-1'] = 'READY_FOR_DISPATCH'
        ..lotTrolleys['lot-1'] = 'trolley-1';
      await mount(tester, api);
      expect(find.byIcon(Icons.notifications_outlined), findsOneWidget);
      expect(find.byTooltip('Notifications (2)'), findsOneWidget);
      expect(find.text('LOT-0'), findsOneWidget);
      expect(find.text('LOT-1'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Accept'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Dispatch'), findsOneWidget);
      await selectReady(tester);
      expect(find.text('LOT-0'), findsNothing);
      expect(find.text('LOT-1'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Dispatch'), findsOneWidget);
      expect(find.byType(BottomSheet), findsNothing);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'bell counts unique actionable cards instead of duplicate notifications',
    (tester) async {
      final api = ReceivingApiFake(count: 4);
      api.records[1]['payload'] = api.records[0]['payload'];
      api.lotStatuses['lot-2'] = 'READY_FOR_DISPATCH';
      api.lotStatuses['lot-3'] = 'COMPLETED';
      await mount(tester, api);
      expect(find.byTooltip('Notifications (2)'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.notifications_outlined));
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), findsNothing);
      api.lotStatuses['lot-0'] = 'AT_STATION';
      await tester.pump(const Duration(seconds: 15));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Notifications (2)'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('bell shows zero when there are no notification cards', (
    tester,
  ) async {
    await mount(tester, ReceivingApiFake(count: 0));
    expect(find.byTooltip('Notifications (0)'), findsOneWidget);
    expect(find.text('0'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'manager dispatches a linked ready lot once with the same green action',
    (tester) async {
      final api = ReceivingApiFake(count: 1)
        ..lotStatuses['lot-0'] = 'READY_FOR_DISPATCH'
        ..lotTrolleys['lot-0'] = 'trolley-1'
        ..dispatchGate = Completer<Map<String, Object?>>();
      await mount(tester, api, readyToDispatch: true);
      expect(
        find.descendant(
          of: find.byType(ProcessManagerDispatchCard),
          matching: find.text('Ready For Dispatch'),
        ),
        findsOneWidget,
      );
      expect(find.byType(ProcessManagerDispatchCard), findsOneWidget);
      expect(find.text('Accept'), findsNothing);
      final action = find.widgetWithText(FilledButton, 'Dispatch');
      final button = tester.widget<FilledButton>(action);
      expect(
        button.style!.backgroundColor!.resolve({}),
        AppColors.dispatchBackground,
      );
      expect(tester.getSize(action).height, 48);
      await tester.tap(action);
      await tester.pump();
      expect(find.text('Dispatching…'), findsOneWidget);
      await tester.tap(find.text('Dispatching…'));
      await tester.pump();
      expect(
        api.requests.where((path) => path == 'POST lots/lot-0/dispatch').length,
        1,
      );
      expect(api.dispatchBody, isNull);
      api.dispatchGate!.complete({
        'lotId': 'lot-0',
        'visitId': 'next-visit',
        'destinationStationId': 'station-2',
        'destinationStation': 'STATION-02',
      });
      await tester.pumpAndSettle();
      expect(find.text('Lot dispatched to STATION-02.'), findsOneWidget);
      expect(find.text('LOT-0'), findsNothing);
      await tester.pump(const Duration(seconds: 15));
      await tester.pumpAndSettle();
      expect(find.text('Accept'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('manager links a trolley with the operator API before dispatch', (
    tester,
  ) async {
    final api = ReceivingApiFake(count: 1)
      ..lotStatuses['lot-0'] = 'READY_FOR_DISPATCH'
      ..tagOverride = {
        'uid': '04:AA:BB',
        'asset_type': 'TROLLEY',
        'trolley_id': 'trolley-1',
      };
    final nfc = ControlledNfc();
    await mount(tester, api, nfc: nfc, readyToDispatch: true);
    expect(find.widgetWithText(FilledButton, 'Dispatch'), findsNothing);
    await tester.tap(find.text('Link trolley'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    nfc.detect('04:AA:BB');
    await tester.pumpAndSettle();
    expect(api.requests, contains('POST lots/lot-0/trolley-link'));
    expect(api.requests.any((path) => path.startsWith('PUT ')), isFalse);
    final feedback = tester.widget<SnackBar>(find.byType(SnackBar));
    expect(feedback.backgroundColor, AppColors.dispatchBackground);
    expect(feedback.behavior, SnackBarBehavior.fixed);
    expect(feedback.content, isA<Text>());
    expect(find.text('Link trolley'), findsNothing);
    await tester.tap(find.widgetWithText(FilledButton, 'Dispatch'));
    await tester.pumpAndSettle();
    expect(api.requests, contains('POST lots/lot-0/dispatch'));
    expect(find.text('Lot dispatched to STATION-02.'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('failed manager dispatch retains the lot and permits retry', (
    tester,
  ) async {
    final api = ReceivingApiFake(count: 1)
      ..lotStatuses['lot-0'] = 'READY_FOR_DISPATCH'
      ..lotTrolleys['lot-0'] = 'trolley-1'
      ..failurePath = 'lots/lot-0/dispatch'
      ..scanFailure = const ApiFailure(ApiFailureKind.access, status: 403);
    await mount(tester, api, readyToDispatch: true);
    await tester.tap(find.widgetWithText(FilledButton, 'Dispatch'));
    await tester.pumpAndSettle();
    expect(find.text('LOT-0'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Dispatch'))
          .onPressed,
      isNotNull,
    );
    api.failurePath = null;
    await tester.tap(find.widgetWithText(FilledButton, 'Dispatch'));
    await tester.pumpAndSettle();
    expect(find.text('Lot dispatched to STATION-02.'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'processing and globally completed lots have no dispatch action',
    (tester) async {
      final api = ReceivingApiFake()
        ..lotStatuses['lot-0'] = 'IN_PROCESS'
        ..lotStatuses['lot-1'] = 'COMPLETED';
      await mount(tester, api);
      expect(find.byType(ProcessManagerDispatchCard), findsNothing);
      expect(find.text('Dispatch'), findsNothing);
      api.lotStatuses['lot-0'] = 'READY_FOR_DISPATCH';
      api.lotTrolleys['lot-0'] = 'trolley-1';
      await tester.pump(const Duration(seconds: 15));
      await tester.pumpAndSettle();
      await selectReady(tester);
      expect(find.byType(ProcessManagerDispatchCard), findsOneWidget);
      expect(find.text('Dispatch'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'incoming lots and notification status follow lot state rather than event type',
    (tester) async {
      final api = ReceivingApiFake();
      api.records[0]['event_type'] = 'LOT_UPDATED';
      api.lotStatuses['lot-1'] = 'AT_STATION';
      await mount(tester, api);
      expect(find.text('LOT-0'), findsOneWidget);
      expect(find.text('LOT-1'), findsOneWidget);
      api.lotStatuses['lot-0'] = 'IN_STORAGE';
      await tester.pump(const Duration(seconds: 15));
      await tester.pumpAndSettle();
      expect(find.text('LOT-0'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'standalone unit scan places directly and displays its physical code',
    (tester) async {
      final api = ReceivingApiFake(count: 1)
        ..tagOverride = {
          'asset_type': 'STORAGE_UNIT',
          'storage_location_id': 'unit-1',
          'storage_unit_code': 'SU-001',
          'storage_unit_name': 'Rack 1',
          'occupied': false,
          'processAssignments': <Object?>[],
        };
      final nfc = ControlledNfc();
      await mount(tester, api, nfc: nfc);
      await tester.tap(find.text('Accept'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      nfc.detect('unit-tag');
      await tester.pumpAndSettle();
      expect(api.placement, {
        'destinationType': 'STORAGE',
        'storageLocationId': 'unit-1',
      });
      expect(find.text('Storage Unit SU-001'), findsOneWidget);
      expect(find.text('Retrieve to trolley'), findsOneWidget);
      expect(find.text('Start'), findsNothing);
      expect(nfc.scans, 1);
      expect(
        api.requests.any((path) => path.contains('storage-areas')),
        isFalse,
      );
      expect(
        api.requests.any((path) => path.startsWith('GET storage-')),
        isFalse,
      );
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'occupied unit keeps scanner open and allows scanning a different unit',
    (tester) async {
      const detail = 'Storage Unit is already occupied';
      final api = ReceivingApiFake(count: 1)
        ..tagOverride = {
          'asset_type': 'STORAGE_UNIT',
          'storage_location_id': 'occupied-unit',
          'storage_unit_code': 'SU-002',
          'occupied': true,
        }
        ..failurePath = 'station-visits/visit-0/receive-and-place'
        ..scanFailure = const ApiFailure(
          ApiFailureKind.request,
          status: 409,
          code: 'STORAGE_UNIT_OCCUPIED',
          message: detail,
        );
      final nfc = ControlledNfc();
      await mount(tester, api, nfc: nfc);
      await tester.tap(find.text('Accept'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      nfc.detect('occupied-tag');
      // The receiving card behind the open scan sheet keeps animating.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text(detail), findsOneWidget);
      expect(api.placement, isNull);
      expect(api.lotStatuses['lot-0'], isNull);
      api.failurePath = null;
      api.tagOverride = {
        'asset_type': 'STORAGE_UNIT',
        'storage_location_id': 'free-unit',
        'storage_unit_code': 'SU-001',
        'occupied': false,
      };
      await tester.tap(find.widgetWithText(FilledButton, 'Scan NFC tag'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      nfc.detect('free-tag');
      await tester.pumpAndSettle();
      expect(api.placement, {
        'destinationType': 'STORAGE',
        'storageLocationId': 'free-unit',
      });
      expect(find.text('Storage Unit SU-001'), findsOneWidget);
      expect(nfc.scans, 2);
      await tester.pumpWidget(const SizedBox());
    },
  );

  for (final type in ['STORAGE_AREA', 'STROAGE_AREA']) {
    testWidgets('$type does not send an unsupported backend destination', (
      tester,
    ) async {
      final api = ReceivingApiFake()
        ..tagOverride = {'asset_type': type, 'storage_area_id': 'area-1'};
      final nfc = ControlledNfc();
      await mount(tester, api, nfc: nfc);
      await tester.tap(find.widgetWithText(FilledButton, 'Accept').first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      nfc.detect('storage-area');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(api.placement, isNull);
      expect(find.text('LOT-0'), findsOneWidget);
      expect(
        api.requests.any((path) => path.contains('storage-units')),
        isFalse,
      );
      await tester.pumpWidget(const SizedBox());
    });
  }

  for (final path in [
    'nfc/resolve',
    'station-visits/visit-0/receive-and-place',
  ]) {
    testWidgets('receiving displays backend error from $path', (tester) async {
      const detail =
          'Backend rule: this tag cannot receive the dispatched lot.';
      final api = ReceivingApiFake();
      final nfc = ControlledNfc();
      await mount(tester, api, nfc: nfc);
      await tester.tap(find.widgetWithText(FilledButton, 'Accept').first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      api.failurePath = path;
      api.scanFailure = const ApiFailure(
        ApiFailureKind.request,
        status: 409,
        code: 'NEW_RULE',
        message: detail,
      );
      nfc.detect('machine');
      // The card behind the open scanner keeps its receiving spinner active.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text(detail), findsOneWidget);
      expect(api.placement, isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('manager uses shared lot cards and the listing refresh icon', (
    tester,
  ) async {
    final api = ReceivingApiFake();
    await mount(tester, api);
    expect(find.byType(IncomingLotCard), findsNWidgets(2));
    expect(find.byType(LotCardFrame), findsNWidgets(2));
    final cards = find.byType(Card);
    for (final card in tester.widgetList<Card>(cards)) {
      expect(card.color, AppColors.paper);
      expect(card.margin, const EdgeInsets.only(bottom: AppTheme.listItemGap));
      expect(
        card.shape,
        const RoundedRectangleBorder(borderRadius: AppTheme.radius),
      );
    }
    Rect surface(Finder card) => tester.getRect(
      find.descendant(of: card, matching: find.byType(Material)).first,
    );
    expect(
      surface(cards.at(1)).top - surface(cards.first).bottom,
      AppTheme.listItemGap,
    );
    final accept = find.widgetWithText(FilledButton, 'Accept');
    expect(tester.getSize(accept.first).height, 48);
    final refresh = find.byTooltip('Refresh');
    expect(
      tester
          .widget<IconButton>(
            find.ancestor(of: refresh, matching: find.byType(IconButton)).first,
          )
          .style!
          .splashFactory,
      NoSplash.splashFactory,
    );
    final oldReads = api.requests.length;
    final gate = Completer<Map<String, Object?>>();
    api.notificationGate = gate;
    await tester.tap(refresh);
    await tester.pump();
    expect(api.requests.skip(oldReads), [
      'GET auth/me',
      'GET notifications?page=0&size=20$activeStatusQuery',
    ]);
    expect(find.text('LOT-0'), findsOneWidget);
    expect(
      find.descendant(
        of: refresh,
        matching: find.byType(CircularProgressIndicator),
      ),
      findsOneWidget,
    );
    gate.complete({
      'items': api.liveRecords,
      'page': 0,
      'size': 20,
      'totalElements': 2,
    });
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: refresh,
        matching: find.byType(CircularProgressIndicator),
      ),
      findsNothing,
    );
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('main list pages infinitely and scrolls back to the top', (
    tester,
  ) async {
    final api = ReceivingApiFake(count: 25);
    await mount(tester, api);
    expect(find.byTooltip('Notifications (20)'), findsOneWidget);
    final list = find.byType(Scrollable).first;
    expect(find.text('Load more'), findsNothing);
    expect(find.byTooltip('Scroll to top'), findsNothing);
    await tester.scrollUntilVisible(find.text('LOT-24'), 500, scrollable: list);
    await tester.pumpAndSettle();
    expect(find.byTooltip('Notifications (25)'), findsOneWidget);
    expect(
      api.requests,
      contains('GET notifications?page=1&size=20$activeStatusQuery'),
    );
    expect(find.text('LOT-24'), findsOneWidget);
    expect(find.byTooltip('Scroll to top'), findsOneWidget);
    expect(
      api.requests
          .where(
            (path) =>
                path == 'GET notifications?page=1&size=20$activeStatusQuery',
          )
          .length,
      1,
    );
    await tester.tap(find.byTooltip('Scroll to top'));
    await tester.pumpAndSettle();
    final scroll = tester.widget<CustomScrollView>(
      find.byType(CustomScrollView),
    );
    expect(scroll.controller!.offset, 0);
    expect(find.text('LOT-0'), findsOneWidget);
    expect(find.byTooltip('Scroll to top'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'infinite notification paging keeps cards and retries a failed page',
    (tester) async {
      final api = ReceivingApiFake(count: 25)
        ..failurePath = 'notifications?page=1&size=20$activeStatusQuery'
        ..scanFailure = const ApiFailure(ApiFailureKind.network);
      await mount(tester, api);
      final list = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(
        find.text('Retry'),
        500,
        scrollable: list,
      );
      await tester.pumpAndSettle();
      expect(
        api.requests
            .where(
              (path) =>
                  path == 'GET notifications?page=1&size=20$activeStatusQuery',
            )
            .length,
        1,
      );
      api.failurePath = null;
      await tester.ensureVisible(find.text('Retry'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('LOT-24'),
        500,
        scrollable: list,
      );
      expect(find.text('LOT-24'), findsOneWidget);
      expect(
        api.requests
            .where(
              (path) =>
                  path == 'GET notifications?page=1&size=20$activeStatusQuery',
            )
            .length,
        2,
      );
      expect(find.text('Load more'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('duplicate notifications produce one main card per lot', (
    tester,
  ) async {
    final api = ReceivingApiFake();
    api.records[1]['payload'] = api.records[0]['payload'];
    await mount(tester, api);
    expect(find.text('LOT-0'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Accept'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'accept and place uses one destination scan and the backend contract',
    (tester) async {
      final api = ReceivingApiFake();
      final nfc = ControlledNfc();
      await mount(tester, api, nfc: nfc);
      await tester.tap(find.widgetWithText(FilledButton, 'Accept').first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(nfc.scans, 1);
      nfc.detect('machine');
      await tester.pumpAndSettle();
      expect(api.placement, {
        'destinationType': 'PROCESS_AREA',
        'processExecutionId': 'execution-1',
      });
      expect(find.text('LOT-0'), findsOneWidget);
      expect(find.text('LOT-1'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
