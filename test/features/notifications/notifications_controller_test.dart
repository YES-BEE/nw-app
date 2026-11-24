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
