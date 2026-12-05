import 'dart:convert';

import '../../../core/data/json_fields.dart';
import '../../../core/data/page.dart';
import '../../../core/network/authenticated_api_client.dart';

typedef IncomingLot = ({
  String visitId,
  String lotId,
  String number,
  String station,
});

enum ReceiptFailure implements Exception { wrongTrolley, wrongDestination }

class LotReceivingRepository {
  const LotReceivingRepository(this._client);

  final AuthenticatedApiClient _client;

  Future<Page<IncomingLot?>> notifications(int page) async => Page.fromJson(
    await _client.get('notifications?page=$page&size=20'),
    (row) {
      if (row['event_type'] != 'INCOMING_LOT') return null;
      final raw = row['payload'];
      final encoded = raw is Map && raw['type'] == 'jsonb' ? raw['value'] : raw;
      final payload = encoded is String ? jsonDecode(encoded) : encoded;
      if (payload is! Map<String, Object?>) {
        throw const FormatException('Invalid notification payload');
      }
      final status = jsonString(payload, 'lotStatus');
      if (status != null && status != 'DISPATCHED') return null;
      return (
        visitId: _required(payload, 'visitId'),
        lotId: _required(payload, 'lotId'),
        number: _required(payload, 'lotNumber'),
        station: _required(payload, 'destinationStation'),
      );
    },
  );

  Future<Map<String, Object?>> _resolve(String uid) =>
      _client.request('nfc/resolve', method: 'POST', body: {'uid': uid});

  Future<void> verifyTrolley(IncomingLot lot, String uid) async {
    final tag = await _resolve(uid);
    if (tag['asset_type'] != 'TROLLEY' ||
        tag['lot_id'] != lot.lotId ||
        tag['lot_status'] != 'DISPATCHED') {
      throw ReceiptFailure.wrongTrolley;
    }
  }

  Future<void> receive(IncomingLot lot, String uid) async {
    final tag = await _resolve(uid);
    final visit = Uri.encodeComponent(lot.visitId);
    final Map<String, Object?> body;
    final storageId = jsonString(tag, 'storage_location_id');
    final processId = jsonString(tag, 'process_id');
    if (tag['asset_type'] == 'STORAGE_UNIT' &&
        storageId != null &&
        storageId.isNotEmpty) {
      // Storage is shared across Stations. The placement transaction checks
      // availability and authorization; a scan is only a snapshot.
      body = {'destinationType': 'STORAGE', 'storageUnitId': storageId};
    } else if (processId != null &&
        tag['station_code'] == lot.station &&
        (tag['asset_type'] == 'PROCESS' || tag['asset_type'] == 'MACHINE')) {
      final execution = await _findExecution(visit, processId);
      body = {
        'destinationType': 'PROCESS_AREA',
        'processExecutionId': execution,
      };
    } else {
      throw ReceiptFailure.wrongDestination;
    }
    final result = await _client.request(
      'station-visits/$visit/receive-and-place',
      method: 'POST',
      body: body,
    );
    if (result['lotId'] != lot.lotId ||
        result['destinationType'] != body['destinationType']) {
      throw const FormatException('Unconfirmed lot receipt');
    }
  }

  Future<String> _findExecution(String visit, String processId) async {
    var loaded = 0;
    for (var page = 0; ; page++) {
      final batch = Page.fromJson(
        await _client.get('station-visits/$visit/processes?page=$page&size=20'),
        (row) => row,
      );
      for (final row in batch.items) {
        if (row['process_id'] == processId && row['status'] == 'PENDING') {
          return jsonId(row);
        }
      }
      loaded += batch.items.length;
      if (batch.items.isEmpty || loaded >= batch.total) {
        throw ReceiptFailure.wrongDestination;
      }
    }
  }

  static String _required(Map<String, Object?> row, String key) {
    final value = jsonString(row, key);
    if (value == null || value.isEmpty) throw FormatException('Missing $key');
    return value;
  }
}
