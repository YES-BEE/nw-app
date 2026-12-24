import 'package:flutter_test/flutter_test.dart';
import 'package:nw_pad/core/data/page.dart';
import 'package:nw_pad/core/network/authenticated_api_client.dart';
import 'package:nw_pad/features/lots/data/lot_work_repository.dart';
import 'package:nw_pad/features/lots/domain/lot.dart';
import 'package:nw_pad/features/lots/domain/process_execution.dart';
import 'package:nw_pad/features/nfc/domain/nfc_tag.dart';
import 'package:nw_pad/features/notifications/domain/manager_process_scope.dart';
import 'package:nw_pad/features/styles/domain/production_style.dart';

class _Session implements RequestAuthorizer {
  @override
  Future<T> authorize<T>(Future<T> Function(String token) operation) =>
      operation('token');
}

class _Api implements ResourceApi {
  int calls = 0;
  String status = 'PENDING';
  @override
  Future<Map<String, Object?>> request(
    String token,
    String path, {
    String method = 'GET',
    Map<String, Object?>? body,
  }) async {
    calls++;
    expect(method, 'POST');
    return {'id': 'execution', 'status': status};
  }
}

void main() {
  test(
    'process action requests reject aliases and wrong types before sending',
    () async {
      final api = _Api();
      final repository = LotWorkRepository(
        AuthenticatedApiClient(transport: api, session: _Session()),
      );
      for (final body in <Map<String, Object?>>[
        {'process_nfc_uid': '04AA'},
        {'passedQuantity': '100'},
        {'machineNfcUids': '04AA'},
        {
          'machineNfcUids': [4],
        },
        {'remarks': false},
      ]) {
        await expectLater(
          repository.transition('execution', 'start', body),
          throwsFormatException,
        );
      }
      expect(api.calls, 0);
    },
  );

  test(
    'process action responses must confirm the backend action status',
    () async {
      final api = _Api();
      final repository = LotWorkRepository(
        AuthenticatedApiClient(transport: api, session: _Session()),
      );
      for (final entry in {
        'start': 'IN_PROGRESS',
        'resume': 'IN_PROGRESS',
        'pause': 'PAUSED',
        'block': 'BLOCKED',
        'unblock': 'PENDING',
        'skip': 'SKIPPED',
        'complete': 'COMPLETED',
      }.entries) {
        api.status = entry.value;
        await repository.transition('execution', entry.key, {});
        api.status = 'WRONG_STATUS';
        await expectLater(
          repository.transition('execution', entry.key, {}),
          throwsFormatException,
        );
      }
    },
  );
  const style = <String, Object?>{
    'id': 'style',
    'style_number': 'STYLE-01',
    'status': 'RELEASED',
    'total_quantity': 100,
    'description': null,
    'released_at': null,
  };
  const lot = <String, Object?>{
    'id': 'lot',
    'lot_number': 'LOT-01',
    'status': 'READY',
    'quantity': null,
    'current_location_type': null,
  };
  const process = <String, Object?>{
    'id': 'execution',
    'process_id': 'process',
    'name': 'Washing',
    'status': 'PENDING',
    'quality': false,
    'nfc_mode': 'PROCESS',
  };

  test(
    'missing required fields cannot become placeholder style or lot cards',
    () {
      for (final key in ['id', 'style_number', 'status', 'total_quantity']) {
        final row = Map<String, Object?>.of(style)..remove(key);
        expect(
          () => ProductionStyle.fromJson(row),
          throwsFormatException,
          reason: key,
        );
      }
      for (final key in ['id', 'lot_number', 'status']) {
        final row = Map<String, Object?>.of(lot)..remove(key);
        expect(() => Lot.fromJson(row), throwsFormatException, reason: key);
      }
      expect(ProductionStyle.fromJson(style).description, isNull);
      expect(ProductionStyle.fromJson(style).releasedAt, isNull);
      expect(Lot.fromJson(lot).quantity, isNull);
      expect(Lot.fromJson(lot).currentLocation, isNull);
    },
  );

  test('integers and dates are not coerced or silently discarded', () {
    for (final quantity in ['100', double.nan, double.infinity, false]) {
      expect(
        () => ProductionStyle.fromJson({...style, 'total_quantity': quantity}),
        throwsFormatException,
      );
      expect(
        () => Lot.fromJson({...lot, 'quantity': quantity}),
        throwsFormatException,
      );
    }
    expect(
      () => ProductionStyle.fromJson({...style, 'released_at': 'invalid'}),
      throwsFormatException,
    );
  });

  test(
    'process execution requires its actual fields without code or mode defaults',
    () {
      for (final key in [
        'process_id',
        'name',
        'status',
        'quality',
        'nfc_mode',
      ]) {
        final row = Map<String, Object?>.of(process)..remove(key);
        expect(
          () => ProcessExecution.fromJson(row),
          throwsFormatException,
          reason: key,
        );
      }
      final alias = Map<String, Object?>.of(process)..remove('name');
      expect(
        () => ProcessExecution.fromJson({...alias, 'code': 'P-01'}),
        throwsFormatException,
      );
      expect(
        () => ProcessExecution.fromJson({...process, 'quality': 'false'}),
        throwsFormatException,
      );
    },
  );

  test(
    'pagination requires the backend envelope and consistent numeric fields',
    () {
      const page = <String, Object?>{
        'items': [],
        'page': 0,
        'size': 10,
        'totalElements': 0,
      };
      for (final key in page.keys) {
        final row = Map<String, Object?>.of(page)..remove(key);
        expect(
          () => Page.fromJson(row, Lot.fromJson),
          throwsFormatException,
          reason: key,
        );
      }
      for (final overrides in <Map<String, Object?>>[
        {'page': -1},
        {'size': 0},
        {'totalElements': 0.0},
        {'items': '[]'},
        {
          'items': [lot],
          'totalElements': 0,
        },
      ]) {
        expect(
          () => Page.fromJson({...page, ...overrides}, Lot.fromJson),
          throwsFormatException,
        );
      }
    },
  );

  test(
    'missing and mistyped assignment flags are rejected rather than treated as inactive',
    () {
      expect(() => ManagerProcessScope.fromJson({}), throwsFormatException);
      for (final flag in ['activeOnShift', 'processActive', 'stationActive']) {
        final assignment = <String, Object?>{
          'processId': 'process',
          'stationId': 'station',
          'activeOnShift': true,
          'processActive': true,
          'stationActive': true,
        }..remove(flag);
        expect(
          () => ManagerProcessScope.fromJson({
            'processAssignments': [assignment],
          }),
          throwsFormatException,
        );
        expect(
          () => ManagerProcessScope.fromJson({
            'processAssignments': [
              {...assignment, flag: 'true'},
            ],
          }),
          throwsFormatException,
        );
      }
      expect(
        ManagerProcessScope.fromJson({
          'processAssignments': [],
        }).processesByStation,
        isEmpty,
      );
    },
  );

  test('NFC resolve uses canonical fields and asset references', () {
    expect(
      NfcTag.fromJson({
        'uid': '04AA',
        'asset_type': 'PROCESS',
        'process_id': 'process',
      }).processId,
      'process',
    );
    for (final tag in <Map<String, Object?>>[
      {'uid': '04AA', 'assetType': 'PROCESS', 'processId': 'process'},
      {'uid': '04AA', 'asset_type': 'TROLLEY', 'trolleyId': 'trolley'},
      {'asset_type': 'TROLLEY', 'trolley_id': 'trolley'},
      {'uid': '04AA', 'asset_type': 'STROAGE_AREA', 'storage_area_id': 'area'},
    ]) {
      expect(() => NfcTag.fromJson(tag), throwsFormatException);
    }
  });
}
