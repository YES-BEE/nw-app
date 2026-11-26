import 'dart:async';
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:nw_pad/core/network/authenticated_api_client.dart';
import 'package:nw_pad/features/notifications/data/notifications_repository.dart';
import 'package:nw_pad/features/notifications/domain/app_notification.dart';
import 'package:nw_pad/features/notifications/presentation/notifications_controller.dart';
import '../../support/receiving_api_fake.dart';

class Session implements RequestAuthorizer {
  @override
  Future<T> authorize<T>(Future<T> Function(String token) operation) =>
      operation('token');
}

void main() {
  NotificationsRepository repository(ReceivingApiFake api) =>
      NotificationsRepository(
        AuthenticatedApiClient(transport: api, session: Session()),
      );

  test('expanded payload accepts lot, progress, process and step fields', () {
    final item = AppNotification.fromJson({
      'id': 'notice',
      'created_at': '2026-11-25T09:00:00Z',
      'payload': {
        'lotId': 'lot',
        'lotNumber': 'LOT-01',
        'visitId': 'visit',
        'styleId': 'style',
        'styleNumber': 'STYLE-01',
        'lotStatus': 'DISPATCHED',
        'quantity': 120.5,
        'trolleyId': 'trolley',
        'trolleyCode': 'T-01',
        'routeSequence': 2,
        'destinationStationId': 'station',
        'destinationStation': 'S-01',
        'destinationStationName': 'Washing station',
        'currentLocationType': 'TROLLEY',
        'currentLocationId': 'trolley',
        'createdAt': '2026-11-25T08:00:00Z',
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
          '${prefix}StepId': '$prefix-step',
          '${prefix}StepSequence': prefix == 'current' ? 2 : 3,
          '${prefix}StepStatus': 'DISPATCHED',
          '${prefix}StepStationId': '$prefix-station',
          '${prefix}StepStationCode': '$prefix-station-code',
          '${prefix}StepStationName': '$prefix station name',
        },
      },
    });
    expect(item.quantity, 120.5);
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
    for (final process in [item.currentProcess, item.nextProcess]) {
      expect(process.executionId, endsWith('-execution'));
      expect(process.id, endsWith('-process'));
      expect(process.name, endsWith(' name'));
      expect(process.code, endsWith('-code'));
      expect(process.status, 'PENDING');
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
    'old visits are filtered before deduplicating a lot at its later step',
    () async {
      final api = ReceivingApiFake(count: 2);
      (api.records[1]['payload'] as Map<String, Object?>).addAll({
        'lotId': 'lot-0',
        'visitId': 'visit-new',
        'routeSequence': 2,
      });
      api.lotRouteSequences['lot-0'] = 2;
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
        (row['payload'] as Map<String, Object?>)['destinationStationId'] =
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
      (api.records[0]['payload'] as Map<String, Object?>).remove(
        'routeSequence',
      );
      (api.records[1]['payload'] as Map<String, Object?>).remove(
        'destinationStationId',
      );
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
    'snapshot metadata is not current after the live lot version changes',
    () async {
      final api = ReceivingApiFake(count: 1);
      (api.records[0]['payload'] as Map<String, Object?>)['progressPercent'] =
          30.5;
      var item = (await repository(api).fetchPage(0)).items.single;
      expect(item.snapshotIsCurrent, isTrue);
      expect(item.progressPercent, 30.5);
      api.lotVersions['lot-0'] = 8;
      item = (await repository(api).fetchPage(0)).items.single;
      expect(item.snapshotIsCurrent, isFalse);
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
          'GET notifications?page=0&size=20',
          'GET notifications?page=1&size=20',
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
      api.assignments.clear();
      await feed.load();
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
    gate.complete({'items': api.records, 'totalElements': 2});
    await pending;
    expect(feed.items, isEmpty);
  });

  test('notification parser supports the existing JSONB payload format', () {
    final item = AppNotification.fromJson({
      'id': 'notice',
      'event_type': 'INCOMING_LOT',
      'payload': {
        'type': 'jsonb',
        'value': jsonEncode({
          'visitId': 'visit',
          'lotId': 'lot',
          'lotNumber': 'LOT-01',
          'destinationStation': 'STATION-01',
        }),
      },
    });
    expect(item.incoming, isFalse);
    expect(item.withLotStatus('DISPATCHED').incoming, isTrue);
    expect(item.lotNumber, 'LOT-01');
    expect(item.station, 'STATION-01');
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
    'incoming status follows current lot status regardless of event type or payload snapshot',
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
    'duplicate notifications read the current lot only once per page',
    () async {
      final api = ReceivingApiFake(count: 2);
      (api.records[1]['payload'] as Map<String, Object?>)['lotId'] = 'lot-0';
      final repository = NotificationsRepository(
        AuthenticatedApiClient(transport: api, session: Session()),
      );
      final batch = await repository.fetchPage(0);
      expect(batch.items.every((item) => item.incoming), isTrue);
      expect(api.requests.where((path) => path == 'GET lots/lot-0').length, 1);
      final feed = NotificationsController(repository);
      addTearDown(feed.dispose);
      await feed.load(reset: true);
      expect(feed.items.length, 2);
      expect(feed.itemsByLot.length, 1);
    },
  );
}
