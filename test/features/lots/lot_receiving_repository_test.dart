import 'package:flutter_test/flutter_test.dart';
import 'package:nw_pad/core/network/api_failure.dart';
import 'package:nw_pad/core/network/authenticated_api_client.dart';
import 'package:nw_pad/core/network/api_failure.dart';
import 'package:nw_pad/features/lots/data/lot_receiving_repository.dart';

class _Session implements RequestAuthorizer {
  @override
  Future<T> authorize<T>(Future<T> Function(String token) operation) =>
      operation('test-token');
}

class _Transport implements ResourceApi {
  final requests = <String>[];
  Map<String, Object?>? placement;
  String processStatus = 'PENDING';
  bool includeProcess = true;
  ApiFailure? placementFailure;
  Map<String, Object?>? tagOverride;
  Map<String, Object?>? executionOverride;
  bool secondPage = false;
  List<Map<String, Object?>>? executionRows;

  @override
  Future<Map<String, Object?>> request(
    String token,
    String path, {
    String method = 'GET',
    Map<String, Object?>? body,
  }) async {
    requests.add('$method $path');
    if (path.startsWith('station-visits/visit/processes?') &&
        executionRows != null) {
      final page = int.parse(Uri.parse(path).queryParameters['page']!);
      return {
        'page': 0,
        'size': 20,
        'totalElements': executionRows!.length,
        'items': executionRows!.skip(page * 20).take(20).toList(),
      };
    }
    return switch (path) {
      'lots/lot' => {'id': 'lot', 'status': 'DISPATCHED'},
      'notifications?page=0&size=20' => {
        'page': 0,
        'size': 20,
        'totalElements': 1,
        'items': [
          {
            'id': 'notification-1',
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
      'nfc/resolve' => {
        'uid': body!['uid'],
        ...(tagOverride ??
            switch (body['uid']) {
              'trolley' => {
                'asset_type': 'TROLLEY',
                'trolley_id': 'trolley',
                'lot_id': 'lot',
                'lot_status': 'DISPATCHED',
              },
              'machine' => {
                'asset_type': 'MACHINE',
                'station_code': 'OTHER',
                'process_id': 'process',
              },
              'storage' => {
                'asset_type': 'STORAGE_UNIT',
                'station_code': 'OTHER',
                'storage_location_id': 'storage',
              },
              _ => {
                'asset_type': 'STATION',
                'station_code': 'OTHER',
                'station_id': 'station',
              },
            }),
      },
      'station-visits/visit/processes?page=0&size=20' => {
        'page': 0,
        'size': 20,
        'totalElements': secondPage
            ? 2
            : includeProcess
            ? 1
            : 0,
        'items': [
          if (includeProcess)
            executionOverride ??
                {
                  'id': 'execution',
                  'process_id': secondPage ? 'another-process' : 'process',
                  'status': processStatus,
                },
        ],
      },
      'station-visits/visit/processes?page=1&size=20' => {
        'page': 0,
        'size': 20,
        'totalElements': 2,
        'items': [
          {'id': 'second-execution', 'process_id': 'process'},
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
      'lotId': 'lot',
      'destinationType': body?['destinationType'],
      'placedAt': '2026-11-26T13:33:08Z',
    };
  }
}

void main() {
  for (final matchIndex in [1, 21]) {
    test(
      'uses resolved process_id to select the matching execution at row $matchIndex',
      () async {
        const scannedProcess = '38512cb1-4bd5-49ca-9e9f-10ddba5768ed';
        const selectedExecution = '82718c12-63c1-4b98-832b-ac238843da6f';
        final transport = _Transport()
          ..tagOverride = {
            'asset_type': 'PROCESS',
            'tag_id': 'tag-id',
            'station_id': 'station-id',
            'process_id': scannedProcess,
            'processId': 'different-alias-value',
          }
          ..executionRows = List.generate(
            matchIndex + 1,
            (index) => {
              'id': index == matchIndex
                  ? selectedExecution
                  : 'unrelated-execution-$index',
              'process_id': index == matchIndex
                  ? scannedProcess
                  : 'unrelated-process-$index',
              'status': 'PENDING',
            },
          );
        final repository = LotReceivingRepository(
          AuthenticatedApiClient(transport: transport, session: _Session()),
        );
        await repository.receive((
          visitId: 'visit',
          lotId: 'lot',
          number: 'LOT-01',
          station: 'STATION-01',
          styleNumber: null,
        ), 'scanned-uid');
        expect(
          transport.requests,
          contains('GET station-visits/visit/processes?page=0&size=20'),
        );
        expect(transport.placement, {
          'destinationType': 'PROCESS_AREA',
          'processExecutionId': selectedExecution,
        });
        expect(
          transport.requests.any((path) => path.contains(scannedProcess)),
          isFalse,
        );
        if (matchIndex >= 20) {
          expect(
            transport.requests,
            contains('GET station-visits/visit/processes?page=1&size=20'),
          );
        }
      },
    );
  }

  const lot = (
    visitId: 'visit',
    lotId: 'lot',
    number: 'LOT-01',
    station: 'STATION-01',
    styleNumber: null,
  );
  LotReceivingRepository repository(_Transport transport) =>
      LotReceivingRepository(
        AuthenticatedApiClient(transport: transport, session: _Session()),
      );

  for (final type in ['PROCESS', 'MACHINE', 'STORAGE_UNIT']) {
    test('uses canonical backend fields for $type placement', () async {
      final storage = type == 'STORAGE_UNIT';
      final transport = _Transport()
        ..tagOverride = {
          'asset_type': type,
          if (storage)
            'storage_location_id': 'unit'
          else
            'process_id': 'process',
        };
      await repository(transport).receive(lot, 'tag');
      expect(
        transport.placement,
        storage
            ? {'destinationType': 'STORAGE', 'storageLocationId': 'unit'}
            : {
                'destinationType': 'PROCESS_AREA',
                'processExecutionId': 'execution',
              },
      );
    });
  }
  test(
    'occupied standalone unit propagates backend detail without inventing a placement',
    () async {
      const failure = ApiFailure(
        ApiFailureKind.request,
        status: 409,
        code: 'STORAGE_UNIT_OCCUPIED',
        message: 'Storage Unit is already occupied',
      );
      final transport = _Transport()
        ..tagOverride = {
          'asset_type': 'STORAGE_UNIT',
          'storage_location_id': 'unit',
          'storage_unit_code': 'SU-001',
          'occupied': true,
        }
        ..placementFailure = failure;
      await expectLater(
        repository(transport).receive(lot, 'unit-tag'),
        throwsA(same(failure)),
      );
      expect(transport.requests, [
        'POST nfc/resolve',
        'POST station-visits/visit/receive-and-place',
      ]);
    },
  );
  test('execution lookup pages until canonical process_id matches', () async {
    final transport = _Transport()..secondPage = true;
    await repository(transport).receive(lot, 'machine');
    expect(transport.placement, {
      'destinationType': 'PROCESS_AREA',
      'processExecutionId': 'second-execution',
    });
  });
  for (final tag in <Map<String, Object?>>[
    {'assetType': 'PROCESS', 'processId': 'process'},
    {'asset_type': 'PROCESS', 'processId': 'process'},
    {'asset_type': 'PROCESS', 'processExecutionId': 'execution'},
    {'asset_type': 'PROCESS', 'process_execution_id': 'execution'},
    {'asset_type': 'STORAGE_UNIT', 'storageLocationId': 'unit'},
    {'asset_type': 'STROAGE_AREA', 'storage_area_id': 'area'},
  ]) {
    test('rejects noncontract NFC aliases: $tag', () async {
      final transport = _Transport()..tagOverride = tag;
      await expectLater(
        repository(transport).receive(lot, 'tag'),
        throwsFormatException,
      );
      expect(transport.placement, isNull);
    });
  }
  for (final tag in <Map<String, Object?>>[
    {'asset_type': 'STORAGE_AREA', 'storage_area_id': 'area'},
    {'asset_type': 'STATION', 'station_id': 'station'},
    {'asset_type': 'TROLLEY', 'trolley_id': 'trolley'},
  ]) {
    test('does not invent a placement destination for $tag', () async {
      final transport = _Transport()..tagOverride = tag;
      await expectLater(
        repository(transport).receive(lot, 'tag'),
        throwsFormatException,
      );
      expect(transport.placement, isNull);
    });
  }
  test(
    'missing execution is sent as nullable command field for backend validation',
    () async {
      const failure = ApiFailure(
        ApiFailureKind.request,
        status: 409,
        code: 'PROCESS_REQUIRED',
        message: 'Process execution is required',
      );
      final transport = _Transport()
        ..includeProcess = false
        ..placementFailure = failure;
      await expectLater(
        repository(transport).receive(lot, 'machine'),
        throwsA(same(failure)),
      );
      expect(transport.placement, {
        'destinationType': 'PROCESS_AREA',
        'processExecutionId': null,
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
