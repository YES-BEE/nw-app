import 'dart:async';

import 'package:nw_pad/core/network/api_failure.dart';
import 'package:nw_pad/core/network/authenticated_api_client.dart';
import 'package:nw_pad/features/nfc/domain/nfc_service.dart';

class StorageNfcFake implements NfcService {
  Completer<ScanResult>? pending;
  int scanCalls = 0;
  @override
  Future<NfcStatus> availability() async => NfcStatus.enabled;
  @override
  Future<ScanResult> scan({required String readerMessage}) {
    scanCalls++;
    pending = Completer<ScanResult>();
    return pending!.future;
  }

  void detect(String uid) => pending!.complete(
    ScanResult(identifier: uid, scannedAt: DateTime.utc(2026)),
  );
  @override
  Future<void> cancel() async {
    if (pending != null && !pending!.isCompleted) {
      pending!.completeError(const ScanCancelled());
    }
  }
}

class StorageApiFake implements ResourceApi, RequestAuthorizer {
  AuthenticatedApiClient get client =>
      AuthenticatedApiClient(transport: this, session: this);
  bool occupied = true;
  bool visible = true;
  bool wrongUnit = false;
  ApiFailure? placementFailure;
  ApiFailure? retrievalFailure;
  Completer<Map<String, Object?>>? retrievalGate;
  int placements = 0;
  int retrievals = 0;
  final requests = <String>[];

  @override
  Future<T> authorize<T>(Future<T> Function(String token) operation) =>
      operation('test-token');

  @override
  Future<Map<String, Object?>> request(
    String token,
    String path, {
    String method = 'GET',
    Map<String, Object?>? body,
  }) async {
    requests.add('$method $path');
    if (path == 'notifications?page=0&size=20') {
      return {
        'items': [
          {
            'event_type': 'INCOMING_LOT',
            'payload': {
              'visitId': 'visit-1',
              'lotId': 'lot-1',
              'lotNumber': 'L-100',
              'destinationStation': '02',
            },
          },
        ],
        'totalElements': 1,
      };
    }
    if (path == 'nfc/resolve') {
      return body?['uid'] == 'unit'
          ? {
              'asset_type': wrongUnit ? 'PROCESS' : 'STORAGE_UNIT',
              'storage_location_id': 'unit-1',
              'storage_unit_code': 'SU-001',
              'station_code': null,
              'storage_unit_active': true,
              'occupied': occupied,
            }
          : {
              'asset_type': 'TROLLEY',
              'trolley_id': 'trolley-1',
              'lot_id': body?['uid'] == 'incoming-trolley' ? 'lot-1' : null,
              'lot_status': 'DISPATCHED',
            };
    }
    if (path == 'storage-units/unit-1/occupancies?page=0&size=1') {
      return {
        'items': visible
            ? [
                {'id': 'occupancy-1', 'lot_id': 'lot-1', 'lot_number': 'L-100'},
              ]
            : <Object?>[],
        'totalElements': visible ? 1 : 0,
      };
    }
    if (path == 'station-visits/visit-1/receive-and-place') {
      placements++;
      if (placementFailure case final failure?) throw failure;
      return {'lotId': 'lot-1', 'destinationType': 'STORAGE'};
    }
    if (path == 'storage-units/unit-1/retrieve') {
      retrievals++;
      if (retrievalFailure case final failure?) throw failure;
      if (retrievalGate case final gate?) {
        final result = await gate.future;
        if (result['retrieved'] == true) occupied = false;
        return result;
      }
      occupied = false;
      return {'retrieved': true, 'lotId': 'lot-1', 'trolleyId': 'trolley-1'};
    }
    throw StateError('Unexpected request: $method $path');
  }
}
