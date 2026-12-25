import 'dart:async';
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:nw_pad/core/network/authenticated_api_client.dart';
import 'package:nw_pad/features/notifications/data/notifications_repository.dart';
import 'package:nw_pad/features/notifications/domain/app_notification.dart';
import 'package:nw_pad/features/notifications/domain/manager_lot_filter.dart';
import 'package:nw_pad/features/notifications/presentation/notifications_controller.dart';
import '../../support/receiving_api_fake.dart';

class Session implements RequestAuthorizer {
  @override
  Future<T> authorize<T>(Future<T> Function(String token) operation) =>
      operation('token');
}

NotificationsRepository repository(ReceivingApiFake api) =>
    NotificationsRepository(
      AuthenticatedApiClient(transport: api, session: Session()),
    );

void main() {
  test(
    'paused process query paginates matching assigned work and preserves search',
    () async {
      final api = ReceivingApiFake(count: 31);
      for (var index = 0; index < 31; index++) {
        api.lotStatuses['lot-$index'] = 'AT_STATION';
        api.lotProcessRows['lot-$index'] = [
          {
            ...api.processRows.first,
            'status': index < 25 ? 'PAUSED' : 'IN_PROGRESS',
          },
        ];
      }
      // A paused process belonging to someone else must not include this lot.
      api.lotProcessRows['lot-30'] = [
        {...api.processRows.first, 'status': 'PENDING'},
        {
          ...api.processRows.first,
          'id': 'other-execution',
          'process_id': 'other-process',
          'status': 'PAUSED',
        },
      ];
      final feed = NotificationsController(repository(api));
      addTearDown(feed.dispose);
      feed.search = 'STYLE-01';
      await feed.setFilter(ManagerLotFilter.paused);
      expect(feed.total, 25);
      expect(feed.itemsByLot.length, 20);
      expect(feed.hasMore, isTrue);
      await feed.load();
      expect(feed.itemsByLot.length, 25);
      expect(feed.hasMore, isFalse);
      expect(
        api.requests,
        contains(
          'GET notifications?page=1&size=20&search=STYLE-01&status=AT_STATION%2CIN_PROCESS%2CIN_STORAGE%2CAT_QC&processStatus=PAUSED',
        ),
      );
      await feed.setFilter(ManagerLotFilter.all);
      expect(feed.total, 31);
      expect(
        api.requests
            .where((request) => request.startsWith('GET notifications?'))
            .last,
        isNot(contains('processStatus')),
      );
    },
  );
  test(
    'cancelled work includes completed current steps but stays assignment scoped',
    () async {
      final api = ReceivingApiFake(count: 2)..preserveProcessStatuses = true;
      api.lotStatuses.addAll({'lot-0': 'CANCELLED', 'lot-1': 'CANCELLED'});
      api.lotStationIds['lot-1'] = 'unassigned-station';
      api.processRows.first['status'] = 'COMPLETED';
      final feed = NotificationsController(repository(api));
      addTearDown(feed.dispose);
      await feed.load(reset: true);
      expect(feed.itemsByLot.map((item) => item.lotId), ['lot-0']);
      expect(feed.itemsByLot.single.cancelled, isTrue);
      await feed.setFilter(ManagerLotFilter.cancelled);
      expect(
        api.requests,
        contains('GET notifications?page=0&size=20&status=CANCELLED'),
      );
    },
  );

  test(
    'notification timestamps use their exact backend field representations',
    () {
      final item = AppNotification.fromJson({
        'id': 'notice',
        'created_at': '2026-11-26T13:52:51.202Z',
        'payload': {
          'lotId': 'lot',
          'processExecutions': <Map<String, Object?>>[],
          'createdAt': 1795699988155,
          'completedAt': '2026-11-26T13:33:08.155Z',
        },
      });
      final expected = DateTime.fromMillisecondsSinceEpoch(
        1795699988155,
        isUtc: true,
      );
      expect(item.lotCreatedAt, expected);
      expect(item.completedAt, expected);
      expect(item.createdAt, DateTime.parse('2026-11-26T13:52:51.202Z'));
      expect(
        () => AppNotification.fromJson({
          'id': 'notice',
          'payload': {
            'lotId': 'lot',
            'processExecutions': <Map<String, Object?>>[],
            'createdAt': '2026-11-26T13:33:08.155Z',
          },
        }),
        throwsFormatException,
      );
      expect(
        () => AppNotification.fromJson({
          'id': 'notice',
          'payload': {
            'lotId': 'lot',
            'processExecutions': <Map<String, Object?>>[],
            'completedAt': 1795699988155,
          },
        }),
        throwsFormatException,
      );
    },
  );

  test('invalid notification payload dates fail with a format error', () {
    for (final key in ['createdAt', 'completedAt']) {
      for (final value in [
        double.nan,
        double.infinity,
        1.5,
        8640000000000001,
        true,
        'invalid',
        <String, Object?>{},
      ]) {
        expect(
          () => AppNotification.fromJson({
            'id': 'notice',
            'payload': {
              'lotId': 'lot',
              'processExecutions': <Map<String, Object?>>[],
              key: value,
            },
          }),
          throwsFormatException,
          reason: '$key: $value',
        );
      }
    }
  });

  testWidgets(
    'status switch invalidates old pages and preserves search on pagination',
    (tester) async {
      final api = ReceivingApiFake(count: 30);
      for (var index = 0; index < 25; index++) {
        api.lotStatuses['lot-$index'] = 'AT_STATION';
      }
      final feed = NotificationsController(repository(api));
      addTearDown(feed.dispose);
      feed.searchNotifications('STYLE-01');
      await tester.pump(const Duration(milliseconds: 350));
      final old = Completer<Map<String, Object?>>();
      api.notificationGate = old;
      final pending = feed.load();
      await tester.pump();
      api.notificationGate = null;
      await feed.setFilter(ManagerLotFilter.atStation);
      expect(
        api.requests.last,
        'GET notifications?page=0&size=20&search=STYLE-01&status=AT_STATION',
      );
      expect(feed.items.length, 20);
      await feed.load();
      expect(
        api.requests.last,
        'GET notifications?page=1&size=20&search=STYLE-01&status=AT_STATION',
      );
      expect(feed.items.length, 25);
      old.complete({'items': [], 'page': 1, 'size': 20, 'totalElements': 0});
      await pending;
      expect(feed.items.length, 25);
      expect(feed.filter, ManagerLotFilter.atStation);
    },
  );

  testWidgets(
    'search debounces, encodes query, resets paging and retains it on refresh',
    (tester) async {
      final api = ReceivingApiFake(count: 30);
      for (final row in api.records.take(25)) {
        (row['payload'] as Map<String, Object?>)['styleNumber'] =
            'Denim & blue';
      }
      final feed = NotificationsController(repository(api));
      addTearDown(feed.dispose);
      await feed.load(reset: true);
      feed.searchNotifications('den');
      await tester.pump(const Duration(milliseconds: 200));
      feed.searchNotifications(' Denim & blue ');
      await tester.pump(const Duration(milliseconds: 200));
      expect(api.requests.any((path) => path.contains('search=')), isFalse);
      expect(feed.searching, isTrue);
      await tester.pump(const Duration(milliseconds: 150));
      expect(feed.searching, isFalse);
      expect(feed.total, 25);
      expect(feed.items.length, 20);
      expect(feed.hasMore, isTrue);
      const page0 =
          'GET notifications?page=0&size=20&search=Denim+%26+blue$activeStatusQuery';
      const page1 =
          'GET notifications?page=1&size=20&search=Denim+%26+blue$activeStatusQuery';
      expect(api.requests, contains(page0));
      await feed.load();
      expect(api.requests.last, page1);
      expect(feed.items.length, 25);
      expect(feed.hasMore, isFalse);
      final before = api.requests.length;
      await feed.load(reset: true, background: true);
      expect(api.requests.skip(before), containsAllInOrder([page0, page1]));
      feed.searchNotifications('');
      await tester.pump(const Duration(milliseconds: 350));
      expect(
        api.requests.last,
        'GET notifications?page=0&size=20$activeStatusQuery',
      );
      expect(feed.total, 30);
      expect(feed.items.length, 20);
    },
  );

  testWidgets('a slow old response cannot overwrite newer search results', (
    tester,
  ) async {
    final api = ReceivingApiFake(count: 2);
    final feed = NotificationsController(repository(api));
    addTearDown(feed.dispose);
    await feed.load(reset: true);
    final stale = Completer<Map<String, Object?>>();
    api.notificationGate = stale;
    final oldRequest = feed.load(reset: true);
    await tester.pump();
    feed.searchNotifications('LOT-1');
    api.notificationGate = null;
    await tester.pump(const Duration(milliseconds: 350));
    expect(feed.items.single.lotId, 'lot-1');
    stale.complete({
      'items': api.liveRecords,
      'page': 0,
      'size': 20,
      'totalElements': 2,
    });
    await oldRequest;
    expect(feed.items.single.lotId, 'lot-1');
    expect(feed.total, 1);
    expect(feed.loading, isFalse);
    expect(feed.failed, isFalse);
  });

  testWidgets('disposing during a search debounce makes no later request', (
    tester,
  ) async {
    final api = ReceivingApiFake();
    final feed = NotificationsController(repository(api));
    feed.searchNotifications('Washing');
    feed.dispose();
    await tester.pump(const Duration(seconds: 1));
    expect(api.requests, isEmpty);
  });

  test('expanded payload accepts lot, progress, process and step fields', () {
    final item = AppNotification.fromJson({
      'id': 'notice',
      'created_at': '2026-11-25T09:00:00Z',
      'payload': {
        'lotId': 'lot',
        'processExecutions': [
          {
            'id': 'execution',
            'process_id': 'process',
            'code': 'P-01',
            'name': 'Washing',
            'status': 'PAUSED',
            'nfc_mode': 'DEVICES',
            'quality': false,
            'reason': 'Waiting',
            'sequence_no': 1,
            'started_at': '2026-11-25T08:00:00Z',
            'completed_at': null,
            'version': 3,
          },
        ],
        'currentMachineId': 'machine',
        'currentMachineName': 'Washer 01',
        'lotNumber': 'LOT-01',
        'visitId': 'visit',
        'styleId': 'style',
        'styleNumber': 'STYLE-01',
        'lotStatus': 'DISPATCHED',
        'quantity': 120,
        'trolleyId': 'trolley',
        'trolleyCode': 'T-01',
        'routeSequence': 2,
        'destinationStationId': 'station',
        'destinationStation': 'S-01',
        'destinationStationName': 'Washing station',
        'currentLocationType': 'TROLLEY',
        'currentLocationId': 'trolley',
        'createdAt': DateTime.parse(
          '2026-11-25T08:00:00Z',
        ).millisecondsSinceEpoch,
        'completedAt': null,
        'version': 8,
        'progressPercent': 33.33,
        'completedRouteSteps': 1,
        'totalRouteSteps': 3,
        for (final prefix in ['current', 'next']) ...{
          '${prefix}ProcessExecutionId': '$prefix-execution',
          '${prefix}ProcessId': '$prefix-process',
          '${prefix}ProcessName': '$prefix name',
          '${prefix}ProcessCode': '$prefix-code',
          '${prefix}ProcessStatus': 'PENDING',
          '${prefix}ProcessNfcMode': 'PROCESS',
          '${prefix}ProcessQuality': false,
          '${prefix}ProcessReason': 'Waiting',
          '${prefix}StepId': '$prefix-step',
          '${prefix}StepSequence': prefix == 'current' ? 2 : 3,
          '${prefix}StepStatus': 'DISPATCHED',
          '${prefix}StepStationId': '$prefix-station',
          '${prefix}StepStationCode': '$prefix-station-code',
          '${prefix}StepStationName': '$prefix station name',
        },
      },
    });
    expect(item.quantity, 120);
    expect(item.lotStatus, 'DISPATCHED');
    expect(item.styleId, 'style');
    expect(item.trolleyCode, 'T-01');
    expect(item.routeSequence, 2);
    expect(item.stationId, 'station');
    expect(item.stationName, 'Washing station');
    expect(item.locationId, 'trolley');
    expect(item.locationType, 'TROLLEY');
    expect(item.createdAt!.hour, 9);
    expect(item.lotCreatedAt!.hour, 8);
    expect(item.completedAt, isNull);
    expect(item.version, 8);
    expect(item.progressPercent, 33.33);
    expect(item.completedRouteSteps, 1);
    expect(item.totalRouteSteps, 3);
    expect(item.currentMachineId, 'machine');
    expect(item.currentMachineName, 'Washer 01');
    expect(item.withWorkContext(processes: []).currentMachineName, 'Washer 01');
    final execution = item.processExecutions.single;
    expect(execution.id, 'execution');
    expect(execution.processId, 'process');
    expect(execution.nfcMode, 'DEVICES');
    expect(execution.quality, isFalse);
    expect(execution.reason, 'Waiting');
    expect(execution.code, 'P-01');
    expect(execution.sequence, 1);
    expect(execution.startedAt, DateTime.parse('2026-11-25T08:00:00Z'));
    expect(execution.completedAt, isNull);
    expect(execution.version, 3);
    expect(() => item.processExecutions.clear(), throwsUnsupportedError);
    expect(
      item.withWorkContext(processes: [execution]).processExecutions,
      same(item.processExecutions),
    );
    for (final process in [item.currentProcess, item.nextProcess]) {
      expect(process.executionId, endsWith('-execution'));
      expect(process.id, endsWith('-process'));
      expect(process.name, endsWith(' name'));
      expect(process.code, endsWith('-code'));
      expect(process.status, 'PENDING');
      expect(process.nfcMode, 'PROCESS');
      expect(process.quality, isFalse);
      expect(process.reason, 'Waiting');
    }
    for (final step in [item.currentStep, item.nextStep]) {
      expect(step.id, endsWith('-step'));
      expect(step.sequence, isIn([2, 3]));
      expect(step.status, 'DISPATCHED');
      expect(step.stationId, endsWith('-station'));
      expect(step.stationCode, endsWith('-station-code'));
      expect(step.stationName, endsWith(' station name'));
    }
  });

  test(
    'missing or malformed embedded executions fail without visit-read fallback',
    () async {
      final api = ReceivingApiFake(count: 1);
      api.omittedPayloadFields['lot-0'] = {'processExecutions'};
      await expectLater(repository(api).fetchPage(0), throwsFormatException);
      expect(
        api.requests.where((path) => path.startsWith('GET station-visits/')),
        isEmpty,
      );
      for (final value in <Object?>[
        null,
        '{}',
        [null],
        [
          {'processId': 'alias'},
        ],
      ]) {
        expect(
          () => AppNotification.fromJson({
            'id': 'notice',
            'payload': {'lotId': 'lot', 'processExecutions': value},
          }),
          throwsFormatException,
        );
      }
      expect(
        AppNotification.fromJson({
          'id': 'notice',
          'payload': {
            'lotId': 'lot',
            'processExecutions': <Map<String, Object?>>[],
          },
        }).processExecutions,
        isEmpty,
      );
    },
  );

  test('summary metadata rejects mistyped quality, NFC mode and reason', () {
    for (final prefix in ['current', 'next']) {
      for (final entry in <String, Object?>{
        '${prefix}ProcessQuality': 'false',
        '${prefix}ProcessNfcMode': 1,
        '${prefix}ProcessReason': false,
      }.entries) {
        expect(
          () => AppNotification.fromJson({
            'id': 'notice',
            'payload': {
              'lotId': 'lot',
              'processExecutions': <Map<String, Object?>>[],
              entry.key: entry.value,
            },
          }),
          throwsFormatException,
        );
      }
    }
  });

  test(
    'same-station cards require unfinished work in the manager own process',
    () async {
      final api = ReceivingApiFake(count: 3);
      api.lotProcessRows['lot-1'] = [
        {'id': 'other', 'process_id': 'other-process', 'status': 'PENDING'},
      ];
      api.lotStatuses['lot-2'] = 'IN_PROCESS';
      api.lotProcessRows['lot-2'] = [
        {'id': 'done', 'process_id': 'process-1', 'status': 'COMPLETED'},
      ];
      final page = await repository(api).fetchPage(0);
      expect(page.items.map((item) => item.lotId), ['lot-0']);
      expect(page.loadedCount, 3);
      expect(page.total, 3);
    },
  );

  for (final flag in ['activeOnShift', 'processActive', 'stationActive']) {
    test('inactive assignment $flag grants no cards', () async {
      final api = ReceivingApiFake()..assignments.first[flag] = false;
      expect((await repository(api).fetchPage(0)).items, isEmpty);
      expect(
        api.requests.where((path) => path.contains('notifications?')),
        isEmpty,
      );
    });
  }

  test(
    'completed own work stays ready for linking until dispatch advances the route',
    () async {
      final api = ReceivingApiFake(count: 1)
        ..lotStatuses['lot-0'] = 'READY_FOR_DISPATCH';
      var page = await repository(api).fetchPage(0);
      expect(page.items.single.readyForDispatch, isTrue);
      expect(page.items.single.trolleyId, isNull);
      api.lotTrolleys['lot-0'] = 'trolley-1';
      page = await repository(api).fetchPage(0);
      expect(page.items.single.trolleyCode, 'Trolley 01');
      api.lotStatuses['lot-0'] = 'DISPATCHED';
      api.lotRouteSequences['lot-0'] = 2;
      expect((await repository(api).fetchPage(0)).items, isEmpty);
      expect((await repository(api).fetchPage(0)).items, isEmpty);
    },
  );

  test(
    'historical notifications use the live current visit before deduplication',
    () async {
      final api = ReceivingApiFake(count: 2);
      (api.records[1]['payload'] as Map<String, Object?>).addAll({
        'lotId': 'lot-0',
        'visitId': 'visit-new',
        'routeSequence': 2,
      });
      api.lotRouteSequences['lot-0'] = 2;
      api.lotStationIds['lot-0'] = 'station-1';
      api.lotVisitIds['lot-0'] = 'visit-new';
      final feed = NotificationsController(repository(api));
      addTearDown(feed.dispose);
      await feed.load(reset: true);
      expect(feed.itemsByLot.single.visitId, 'visit-new');
      expect(feed.itemsByLot.single.routeSequence, 2);
    },
  );

  test(
    'filtered pages preserve paging and a later matching page is loaded',
    () async {
      final api = ReceivingApiFake(count: 25);
      for (final row in api.records.take(20)) {
        api.lotStationIds[(row['payload'] as Map<String, Object?>)['lotId']
                as String] =
            'other-station';
      }
      final feed = NotificationsController(repository(api));
      addTearDown(feed.dispose);
      await feed.load(reset: true);
      expect(feed.items, isEmpty);
      expect(feed.hasMore, isTrue);
      await feed.load();
      expect(feed.items.length, 5);
      expect(feed.hasMore, isFalse);
    },
  );

  test(
    'missing route identity and superseded process work cannot create cards',
    () async {
      final api = ReceivingApiFake(count: 3)..preserveProcessStatuses = true;
      api.omittedPayloadFields['lot-0'] = {'routeSequence'};
      api.omittedPayloadFields['lot-1'] = {'destinationStationId'};
      api.lotStatuses['lot-2'] = 'READY_FOR_DISPATCH';
      api.lotProcessRows['lot-2'] = [
        {
          'id': 'superseded',
          'process_id': 'process-1',
          'status': 'SKIPPED',
          'reason': 'Superseded by Manager route revision: new route',
        },
      ];
      expect((await repository(api).fetchPage(0)).items, isEmpty);
    },
  );

  test(
    'live notification metadata updates without a separate version lookup',
    () async {
      final api = ReceivingApiFake(count: 1);
      (api.records[0]['payload'] as Map<String, Object?>)['progressPercent'] =
          30.5;
      var item = (await repository(api).fetchPage(0)).items.single;
      expect(item.progressPercent, 30.5);
      api.lotVersions['lot-0'] = 8;
      api.lotProgress['lot-0'] = 60;
      item = (await repository(api).fetchPage(0)).items.single;
      expect(item.version, 8);
      expect(item.progressPercent, 60);
      expect(
        api.requests.where((path) => path.startsWith('GET lots/')),
        isEmpty,
      );
    },
  );
  test(
    'feed count comes from backend total and refresh retains loaded pages',
    () async {
      final api = ReceivingApiFake(count: 45);
      final feed = NotificationsController(
        NotificationsRepository(
          AuthenticatedApiClient(transport: api, session: Session()),
        ),
      );
      addTearDown(feed.dispose);
      await feed.load(reset: true);
      expect(feed.items.length, 20);
      expect(feed.total, 45);
      expect(feed.hasMore, isTrue);
      await feed.load();
      expect(feed.items.length, 40);
      final oldRequests = api.requests.length;
      await feed.load(reset: true, background: true);
      expect(feed.items.length, 40);
      expect(
        api.requests
            .skip(oldRequests)
            .where((path) => path.contains('notifications?')),
        [
          'GET notifications?page=0&size=20$activeStatusQuery',
          'GET notifications?page=1&size=20$activeStatusQuery',
        ],
      );
      await feed.load();
      expect(feed.items.length, 45);
      expect(feed.hasMore, isFalse);
    },
  );

  test(
    'assignment removal on a paging request also removes already loaded cards',
    () async {
      final api = ReceivingApiFake(count: 25);
      final feed = NotificationsController(repository(api));
      addTearDown(feed.dispose);
      await feed.load(reset: true);
      expect(feed.items.length, 20);
      expect(feed.hasAssignments, isTrue);
      api.assignments.clear();
      await feed.load();
      expect(feed.hasAssignments, isFalse);
      expect(feed.items, isEmpty);
      expect(feed.hasMore, isFalse);
    },
  );

  test('late notification response after disposal is ignored', () async {
    final gate = Completer<Map<String, Object?>>();
    final api = ReceivingApiFake()..notificationGate = gate;
    final feed = NotificationsController(
      NotificationsRepository(
        AuthenticatedApiClient(transport: api, session: Session()),
      ),
    );
    final pending = feed.load(reset: true);
    feed.dispose();
    gate.complete({
      'items': api.records,
      'page': 0,
      'size': 20,
      'totalElements': 2,
    });
    await pending;
    expect(feed.items, isEmpty);
  });

  test('notification parser rejects legacy JSONB payload wrappers', () {
    expect(
      () => AppNotification.fromJson({
        'id': 'notice',
        'event_type': 'INCOMING_LOT',
        'payload': {
          'type': 'jsonb',
          'value': jsonEncode({
            'visitId': 'visit',
            'lotId': 'lot',
            'lotNumber': 'LOT-01',
            'destinationStation': 'STATION-01',
            'lotStatus': 'DISPATCHED',
          }),
        },
      }),
      throwsFormatException,
    );
    expect(
      () => AppNotification.fromJson({
        'id': 'notice',
        'event_type': 'INCOMING_LOT',
        'payload': {'lotId': 42},
      }),
      throwsFormatException,
    );
  });

  test(
    'incoming status follows the live notification payload regardless of stored event type',
    () async {
      final api = ReceivingApiFake(count: 2);
      api.records[0]['event_type'] = 'ANOTHER_EVENT';
      (api.records[0]['payload'] as Map<String, Object?>)['lotStatus'] =
          'AT_STATION';
      api.lotStatuses['lot-0'] = 'DISPATCHED';
      api.lotStatuses['lot-1'] = 'AT_STATION';
      final feed = NotificationsController(
        NotificationsRepository(
          AuthenticatedApiClient(transport: api, session: Session()),
        ),
      );
      addTearDown(feed.dispose);
      await feed.load(reset: true);
      expect(feed.failed, isFalse);
      expect(feed.items[0].incoming, isTrue);
      expect(feed.items[1].incoming, isFalse);
      expect(feed.items[1].lotStatus, 'AT_STATION');
      api.lotStatuses['lot-0'] = 'IN_STORAGE';
      await feed.load(reset: true);
      expect(feed.items.every((item) => !item.incoming), isTrue);
    },
  );

  test(
    'notification cards use embedded executions without visit or lot reads',
    () async {
      final api = ReceivingApiFake(count: 2);
      (api.records[1]['payload'] as Map<String, Object?>)['lotId'] = 'lot-0';
      final repository = NotificationsRepository(
        AuthenticatedApiClient(transport: api, session: Session()),
      );
      final batch = await repository.fetchPage(0);
      expect(batch.items.every((item) => item.incoming), isTrue);
      expect(
        api.requests.where((path) => path.startsWith('GET lots/')),
        isEmpty,
      );
      expect(
        api.requests.where((path) => path.startsWith('GET station-visits/')),
        isEmpty,
      );
      final feed = NotificationsController(repository);
      addTearDown(feed.dispose);
      await feed.load(reset: true);
      expect(feed.items.length, 2);
      expect(feed.itemsByLot.length, 1);
    },
  );
}
