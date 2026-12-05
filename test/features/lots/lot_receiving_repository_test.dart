import 'package:flutter_test/flutter_test.dart';
import 'package:nw_pad/core/network/api_failure.dart';
import 'package:nw_pad/core/network/authenticated_api_client.dart';
import 'package:nw_pad/features/lots/data/lot_receiving_repository.dart';

class _Session implements RequestAuthorizer {
  @override
  Future<T> authorize<T>(Future<T> Function(String token) operation) =>
      operation('test-token');
}

class _Transport implements ResourceApi {
  final requests = <String>[];
  Map<String, Object?>? placement;
  ApiFailure? placementFailure;
  bool wrongStation = false;
  bool wrongConfirmation = false;
  String notificationStatus = 'DISPATCHED';

  @override
  Future<Map<String, Object?>> request(
    String token,
    String path, {
    String method = 'GET',
    Map<String, Object?>? body,
  }) async {
    requests.add('$method $path');
    return switch (path) {
      'notifications?page=0&size=20' => {
        'totalElements': 1,
        'items': [
          {
            'event_type': 'INCOMING_LOT',
            'payload': {
              'visitId': 'visit',
              'lotId': 'lot',
              'lotNumber': 'LOT-01',
              'destinationStation': 'STATION-01',
              'lotStatus': notificationStatus,
            },
          },
        ],
      },
      'nfc/resolve' => switch (body?['uid']) {
        'trolley' => {
          'asset_type': 'TROLLEY',
          'lot_id': 'lot',
          'lot_status': 'DISPATCHED',
        },
        'machine' => {
          'asset_type': 'MACHINE',
          'station_code': wrongStation ? 'OTHER' : 'STATION-01',
          'process_id': 'process',
        },
        'unit' => {
          'asset_type': 'STORAGE_UNIT',
          'station_code': null,
          'storage_location_id': 'unit-1',
          'storage_unit_code': 'SU-001',
          'storage_unit_active': true,
          'occupied': false,
        },
        _ => {'asset_type': 'PROCESS', 'station_code': 'OTHER'},
      },
      'station-visits/visit/processes?page=0&size=20' => {
        'totalElements': 1,
        'items': [
          {'id': 'execution', 'process_id': 'process', 'status': 'PENDING'},
        ],
      },
      'station-visits/visit/receive-and-place' => _place(body),
      _ => throw UnsupportedError(path),
    };
  }

  Map<String, Object?> _place(Map<String, Object?>? body) {
    placement = body;
    if (placementFailure case final failure?) throw failure;
    return {
      'lotId': wrongConfirmation ? 'other-lot' : 'lot',
      'destinationType': body?['destinationType'],
    };
  }
}

void main() {
  test(
    'given a lot already in storage, does not show its old incoming Station notification',
    () async {
      final transport = _Transport()..notificationStatus = 'IN_STORAGE';
      final repository = LotReceivingRepository(
        AuthenticatedApiClient(transport: transport, session: _Session()),
      );
      expect((await repository.notifications(0)).items.single, isNull);
    },
  );

  test(
    'verifies the trolley and uses the scanned device process execution',
    () async {
      final transport = _Transport();
      final repository = LotReceivingRepository(
        AuthenticatedApiClient(transport: transport, session: _Session()),
      );
      final lot = (await repository.notifications(0)).items.single!;
      await repository.verifyTrolley(lot, 'trolley');
      await expectLater(
        repository.receive(lot, 'other'),
        throwsA(ReceiptFailure.wrongDestination),
      );
      expect(transport.placement, isNull);
      await repository.receive(lot, 'machine');
      expect(
        transport.requests.last,
        'POST station-visits/visit/receive-and-place',
      );
      expect(transport.placement, {
        'destinationType': 'PROCESS_AREA',
        'processExecutionId': 'execution',
      });
    },
  );

  test(
    'given a standalone unit, places a lot without Station ownership',
    () async {
      final transport = _Transport();
      final repository = LotReceivingRepository(
        AuthenticatedApiClient(transport: transport, session: _Session()),
      );
      final lot = (await repository.notifications(0)).items.single!;
      await repository.receive(lot, 'unit');
      expect(transport.placement, {
        'destinationType': 'STORAGE',
        'storageUnitId': 'unit-1',
      });
      expect(
        transport.requests.last,
        'POST station-visits/visit/receive-and-place',
      );
    },
  );

  test(
    'given a device at another Station, rejects it before placement',
    () async {
      final transport = _Transport()..wrongStation = true;
      final repository = LotReceivingRepository(
        AuthenticatedApiClient(transport: transport, session: _Session()),
      );
      final lot = (await repository.notifications(0)).items.single!;
      await expectLater(
        repository.receive(lot, 'machine'),
        throwsA(ReceiptFailure.wrongDestination),
      );
      expect(transport.placement, isNull);
    },
  );

  test(
    'given a concurrent occupancy, preserves the server conflict after a valid empty scan',
    () async {
      final transport = _Transport()
        ..placementFailure = const ApiFailure(
          ApiFailureKind.request,
          code: 'STORAGE_UNIT_OCCUPIED',
          status: 409,
        );
      final repository = LotReceivingRepository(
        AuthenticatedApiClient(transport: transport, session: _Session()),
      );
      final lot = (await repository.notifications(0)).items.single!;
      await expectLater(
        repository.receive(lot, 'unit'),
        throwsA(same(transport.placementFailure)),
      );
      expect(transport.placement?['destinationType'], 'STORAGE');
    },
  );

  test(
    'given an unconfirmed receipt, does not report placement success',
    () async {
      final transport = _Transport()..wrongConfirmation = true;
      final repository = LotReceivingRepository(
        AuthenticatedApiClient(transport: transport, session: _Session()),
      );
      final lot = (await repository.notifications(0)).items.single!;
      await expectLater(repository.receive(lot, 'unit'), throwsFormatException);
    },
  );
}
