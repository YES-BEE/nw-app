import 'package:flutter_test/flutter_test.dart';
import 'package:nw_pad/core/network/api_failure.dart';
import 'package:nw_pad/core/network/authenticated_api_client.dart';
import 'package:nw_pad/features/lots/data/storage_retrieval_repository.dart';
import 'package:nw_pad/features/lots/domain/storage_failure.dart';

class _Session implements RequestAuthorizer {
  @override
  Future<T> authorize<T>(Future<T> Function(String token) operation) =>
      operation('test-token');
}

class _Transport implements ResourceApi {
  final requests = <String>[];
  Map<String, Object?> unit = {
    'asset_type': 'STORAGE_UNIT',
    'storage_location_id': 'unit-1',
    'storage_unit_code': 'SU-001',
    'storage_unit_active': true,
    'occupied': true,
    'station_code': null,
  };
  Map<String, Object?> trolley = {
    'asset_type': 'TROLLEY',
    'trolley_id': 'trolley-1',
    'lot_id': null,
  };
  List<Map<String, Object?>> occupancies = [
    {'id': 'occupancy-1', 'lot_id': 'lot-1', 'lot_number': 'L-100'},
  ];
  ApiFailure? failure;
  Map<String, Object?>? submitted;
  Map<String, Object?> confirmation = {
    'retrieved': true,
    'lotId': 'lot-1',
    'trolleyId': 'trolley-1',
  };

  @override
  Future<Map<String, Object?>> request(
    String token,
    String path, {
    String method = 'GET',
    Map<String, Object?>? body,
  }) async {
    requests.add('$method $path');
    if (path == 'nfc/resolve') return body?['uid'] == 'unit' ? unit : trolley;
    if (path == 'storage-units/unit-1/occupancies?page=0&size=1') {
      return {'items': occupancies, 'totalElements': occupancies.length};
    }
    if (path == 'storage-units/unit-1/retrieve') {
      submitted = body;
      if (failure case final error?) throw error;
      return confirmation;
    }
    throw StateError('Unexpected request: $method $path');
  }
}

void main() {
  late _Transport transport;
  late StorageRetrievalRepository repository;
  setUp(() {
    transport = _Transport();
    repository = StorageRetrievalRepository(
      AuthenticatedApiClient(transport: transport, session: _Session()),
    );
  });

  test(
    'given an occupied standalone unit, retrieves its authorized lot onto a trolley',
    () async {
      final lot = await repository.findStoredLot('unit');
      expect(lot.unitCode, 'SU-001');
      expect(lot.lotNumber, 'L-100');
      await repository.retrieve(lot, 'trolley');
      expect(transport.submitted, {'lotId': 'lot-1', 'trolleyId': 'trolley-1'});
      expect(transport.requests.last, 'POST storage-units/unit-1/retrieve');
    },
  );

  test('given an empty unit, does not attempt retrieval', () async {
    transport.unit['occupied'] = false;
    await expectLater(
      repository.findStoredLot('unit'),
      throwsA(StorageFailure.emptyUnit),
    );
    expect(transport.submitted, isNull);
  });

  test(
    'given a restricted occupancy, does not expose or retrieve another operator lot',
    () async {
      transport.occupancies = [];
      await expectLater(
        repository.findStoredLot('unit'),
        throwsA(
          isA<ApiFailure>().having(
            (e) => e.kind,
            'kind',
            ApiFailureKind.access,
          ),
        ),
      );
      expect(transport.submitted, isNull);
    },
  );

  test(
    'given a non-storage tag, rejects it before loading occupancies',
    () async {
      transport.unit['asset_type'] = 'PROCESS';
      await expectLater(
        repository.findStoredLot('unit'),
        throwsA(StorageFailure.wrongUnit),
      );
      expect(transport.requests, ['POST nfc/resolve']);
    },
  );

  test('given an occupied trolley, never sends a retrieval request', () async {
    final lot = await repository.findStoredLot('unit');
    transport.trolley['lot_id'] = 'another-lot';
    await expectLater(
      repository.retrieve(lot, 'trolley'),
      throwsA(StorageFailure.occupiedTrolley),
    );
    expect(transport.submitted, isNull);
  });

  test(
    'given an inactive unit, rejects it before loading occupancy details',
    () async {
      transport.unit['storage_unit_active'] = false;
      await expectLater(
        repository.findStoredLot('unit'),
        throwsA(
          isA<ApiFailure>().having(
            (e) => e.code,
            'code',
            'STORAGE_UNIT_INACTIVE',
          ),
        ),
      );
      expect(transport.requests, ['POST nfc/resolve']);
    },
  );

  test('given a non-trolley tag, does not send a retrieval request', () async {
    final lot = await repository.findStoredLot('unit');
    transport.trolley['asset_type'] = 'PROCESS';
    await expectLater(
      repository.retrieve(lot, 'trolley'),
      throwsA(StorageFailure.wrongTrolley),
    );
    expect(transport.submitted, isNull);
  });

  test(
    'given a trolley conflict at commit, preserves the server rejection',
    () async {
      final lot = await repository.findStoredLot('unit');
      transport.failure = const ApiFailure(
        ApiFailureKind.request,
        code: 'TROLLEY_OCCUPIED',
        status: 409,
      );
      await expectLater(
        repository.retrieve(lot, 'trolley'),
        throwsA(same(transport.failure)),
      );
    },
  );

  test(
    'given an unconfirmed response, never reports successful retrieval',
    () async {
      final lot = await repository.findStoredLot('unit');
      transport.confirmation['lotId'] = 'another-lot';
      await expectLater(
        repository.retrieve(lot, 'trolley'),
        throwsFormatException,
      );
    },
  );
}
