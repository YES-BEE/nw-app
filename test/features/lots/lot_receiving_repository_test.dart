import 'package:flutter_test/flutter_test.dart';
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
        'totalElements': executionRows!.length,
        'items': executionRows!.skip(page * 20).take(20).toList(),
      };
    }
    return switch (path) {
      'lots/lot' => {'id': 'lot', 'status': 'DISPATCHED'},
      'notifications?page=0&size=20' => {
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
            },
          },
        ],
      },
      'nfc/resolve' =>
        tagOverride ??
            switch (body?['uid']) {
              'trolley' => {
                'asset_type': 'TROLLEY',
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
              _ => {'asset_type': 'STATION', 'station_code': 'OTHER'},
            },
      'station-visits/visit/processes?page=0&size=20' => {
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
    return {'lotId': 'lot', 'destinationType': body?['destinationType']};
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
        final notification = (await repository.notificationRepository.fetchPage(
          0,
        )).items.single;
        await repository.receive(
          LotReceivingRepository.incoming(notification)!,
          'scanned-uid',
        );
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

  for (final key in ['storage_area_id', 'storageAreaId']) {
    test('sends $key as storageAreaId without looking up units', () async {
      final transport = _Transport()
        ..tagOverride = {'asset_type': 'STORAGE_AREA', key: 'area-id'};
      final repository = LotReceivingRepository(
        AuthenticatedApiClient(transport: transport, session: _Session()),
      );
      final notification = (await repository.notificationRepository.fetchPage(
        0,
      )).items.single;
      await repository.receive(
        LotReceivingRepository.incoming(notification)!,
        'tag',
      );
      expect(transport.placement, {
        'destinationType': 'STORAGE_AREA',
        'storageAreaId': 'area-id',
      });
      expect(
        transport.requests.any((path) => path.contains('storage-locations')),
        isFalse,
      );
    });
  }

  test(
    'prefers storage location ID when both location and area are returned',
    () async {
      final transport = _Transport()
        ..tagOverride = {
          'asset_type': 'STORAGE_UNIT',
          'storage_location_id': 'unit-id',
          'storage_area_id': 'area-id',
        };
      final repository = LotReceivingRepository(
        AuthenticatedApiClient(transport: transport, session: _Session()),
      );
      final notification = (await repository.notificationRepository.fetchPage(
        0,
      )).items.single;
      await repository.receive(
        LotReceivingRepository.incoming(notification)!,
        'tag',
      );
      expect(transport.placement, {
        'destinationType': 'STORAGE',
        'storageLocationId': 'unit-id',
      });
    },
  );

  for (final type in ['PROCESS', 'MACHINE', 'STORAGE_UNIT']) {
    test('maps backend $type tag to its required placement ID', () async {
      final storage = type == 'STORAGE_UNIT';
      final transport = _Transport()
        ..tagOverride = {
          'asset_type': type,
          if (storage)
            'storage_location_id': 'unit-id'
          else
            'process_id': 'process',
        };
      final repository = LotReceivingRepository(
        AuthenticatedApiClient(transport: transport, session: _Session()),
      );
      final notification = (await repository.notificationRepository.fetchPage(
        0,
      )).items.single;
      await repository.receive(
        LotReceivingRepository.incoming(notification)!,
        'tag',
      );
      expect(
        transport.placement,
        storage
            ? {'destinationType': 'STORAGE', 'storageLocationId': 'unit-id'}
            : {
                'destinationType': 'PROCESS_AREA',
                'processExecutionId': 'execution',
              },
      );
    });
  }
  for (final type in ['STATION', 'TROLLEY', 'STORAGE_AREA']) {
    test(
      '$type without destination ID keeps backend validation authoritative',
      () async {
        final storage = type == 'STORAGE_AREA';
        final failure = ApiFailure(
          ApiFailureKind.request,
          status: 409,
          message: storage
              ? 'Storage Area is required'
              : 'Process execution is required',
        );
        final transport = _Transport()
          ..tagOverride = {'asset_type': type}
          ..placementFailure = failure;
        final repository = LotReceivingRepository(
          AuthenticatedApiClient(transport: transport, session: _Session()),
        );
        final notification = (await repository.notificationRepository.fetchPage(
          0,
        )).items.single;
        await expectLater(
          repository.receive(
            LotReceivingRepository.incoming(notification)!,
            'tag',
          ),
          throwsA(same(failure)),
        );
        expect(
          transport.placement,
          storage
              ? {'destinationType': 'STORAGE_AREA', 'storageAreaId': null}
              : {'destinationType': 'PROCESS_AREA', 'processExecutionId': null},
        );
      },
    );
  }

  for (final variant in [
    'camelProcess',
    'camelStorage',
    'directExecution',
    'snakeExecution',
    'secondPage',
  ]) {
    test('placement includes resolved destination ID for $variant', () async {
      final transport = _Transport();
      final Map<String, Object?> expected;
      switch (variant) {
        case 'camelStorage':
          transport.tagOverride = {
            'assetType': 'STORAGE_UNIT',
            'storageLocationId': 'unit-123',
          };
          expected = {
            'destinationType': 'STORAGE',
            'storageLocationId': 'unit-123',
          };
        case 'directExecution':
          transport.tagOverride = {
            'assetType': 'PROCESS',
            'processExecutionId': 'execution-123',
          };
          expected = {
            'destinationType': 'PROCESS_AREA',
            'processExecutionId': 'execution-123',
          };
        case 'snakeExecution':
          transport.tagOverride = {
            'asset_type': 'PROCESS',
            'process_execution_id': 'execution-123',
          };
          expected = {
            'destinationType': 'PROCESS_AREA',
            'processExecutionId': 'execution-123',
          };
        case 'secondPage':
          transport.secondPage = true;
          expected = {
            'destinationType': 'PROCESS_AREA',
            'processExecutionId': 'second-execution',
          };
        default:
          transport.tagOverride = {
            'assetType': 'MACHINE',
            'processId': 'process',
          };
          transport.executionOverride = {
            'processId': 'process',
            'processExecutionId': 'execution-123',
          };
          expected = {
            'destinationType': 'PROCESS_AREA',
            'processExecutionId': 'execution-123',
          };
      }
      final repository = LotReceivingRepository(
        AuthenticatedApiClient(transport: transport, session: _Session()),
      );
      final notification = (await repository.notificationRepository.fetchPage(
        0,
      )).items.single;
      await repository.receive(
        LotReceivingRepository.incoming(notification)!,
        'machine',
      );
      expect(transport.placement, expected);
      if (variant == 'directExecution' ||
          variant == 'snakeExecution' ||
          variant == 'camelStorage') {
        expect(
          transport.requests.where((path) => path.contains('/processes?')),
          isEmpty,
        );
      }
    });
  }

  test(
    'sends the scanned device process execution without station or status validation',
    () async {
      final transport = _Transport();
      final repository = LotReceivingRepository(
        AuthenticatedApiClient(transport: transport, session: _Session()),
      );
      final notification = (await repository.notificationRepository.fetchPage(
        0,
      )).items.single;
      final lot = LotReceivingRepository.incoming(notification)!;
      transport.processStatus = 'IN_PROGRESS';
      await repository.receive(lot, 'machine');
      expect(
        transport.requests.last,
        'POST station-visits/visit/receive-and-place',
      );
      expect(transport.placement, {
        'destinationType': 'PROCESS_AREA',
        'processExecutionId': 'execution',
      });
      await repository.receive(lot, 'storage');
      expect(transport.placement, {
        'destinationType': 'STORAGE',
        'storageLocationId': 'storage',
      });
    },
  );

  for (final uid in ['machine', 'other']) {
    test(
      'backend handles missing execution for $uid and its error is preserved',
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
        final repository = LotReceivingRepository(
          AuthenticatedApiClient(transport: transport, session: _Session()),
        );
        final notification = (await repository.notificationRepository.fetchPage(
          0,
        )).items.single;
        final lot = LotReceivingRepository.incoming(notification)!;
        await expectLater(repository.receive(lot, uid), throwsA(same(failure)));
        expect(transport.placement, {
          'destinationType': 'PROCESS_AREA',
          'processExecutionId': null,
        });
      },
    );
  }
}
