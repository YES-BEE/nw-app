import 'package:flutter_test/flutter_test.dart';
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
          'station_code': 'STATION-01',
          'process_id': 'process',
        },
        _ => {'asset_type': 'STORAGE_UNIT', 'station_code': 'OTHER'},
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
    return {'lotId': 'lot', 'destinationType': 'PROCESS'};
  }
}

void main() {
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
        'destinationType': 'PROCESS',
        'processExecutionId': 'execution',
      });
    },
  );
}
