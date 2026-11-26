import '../domain/incoming_lot.dart';
import '../domain/placement_scan.dart';
import '../domain/process_execution.dart';
import '../../notifications/data/notifications_repository.dart';
import '../../notifications/domain/app_notification.dart';

import '../../../core/data/json_fields.dart';
import '../../../core/data/page.dart';
import '../../../core/network/authenticated_api_client.dart';
import 'lot_dispatch_repository.dart';
import 'trolley_link_repository.dart';
import 'lot_work_repository.dart';

class LotReceivingRepository {
  const LotReceivingRepository(this._client);

  final AuthenticatedApiClient _client;
  LotWorkRepository get workRepository => LotWorkRepository(_client);

  Future<void> retrieve(String lotId, String locationId, String uid) async {
    final tag = await _resolve(uid);
    final result = await _client.request(
      'storage-locations/${Uri.encodeComponent(locationId)}/retrieve',
      method: 'POST',
      body: {'lotId': lotId, 'trolleyId': _id(tag, 'trolley_id', 'trolleyId')},
    );
    if (result['retrieved'] != true || result['lotId'] != lotId) {
      throw const FormatException('Unconfirmed storage retrieval');
    }
  }

  NotificationsRepository get notificationRepository =>
      NotificationsRepository(_client);

  LotDispatchRepository get dispatchRepository =>
      LotDispatchRepository(_client);

  TrolleyLinkRepository get trolleyLinkRepository =>
      TrolleyLinkRepository((path, method, body) async {
        if (method == 'PUT' && path.endsWith('/trolley')) {
          final lotPath = path.substring(0, path.length - '/trolley'.length);
          await _client.request(
            '$lotPath/trolley-link',
            method: 'POST',
            body: body,
          );
          return _client.get(lotPath);
        }
        return _client.request(path, method: method, body: body);
      });

  static IncomingLot? incoming(AppNotification notification) {
    if (!notification.incoming) return null;
    return (
      visitId: notification.visitId!,
      lotId: notification.lotId!,
      number: notification.lotNumber!,
      station: notification.stationName ?? notification.station!,
      styleNumber: notification.styleNumber,
    );
  }

  Future<Map<String, Object?>> _resolve(String uid) =>
      _client.request('nfc/resolve', method: 'POST', body: {'uid': uid});

  Future<PlacementScan?> receive(
    IncomingLot lot,
    String uid, {
    List<ProcessExecution>? processes,
  }) async {
    final tag = await _resolve(uid);
    final visit = Uri.encodeComponent(lot.visitId);
    final Map<String, Object?> body;
    final storageId = _id(tag, 'storage_location_id', 'storageLocationId');
    final storageAreaId = _id(tag, 'storage_area_id', 'storageAreaId');
    final processId = _id(tag, 'process_id', 'processId');
    final executionId = _id(tag, 'process_execution_id', 'processExecutionId');
    final assetType = _id(tag, 'asset_type', 'assetType');
    if (assetType == 'STORAGE_AREA' || assetType == 'STROAGE_AREA') {
      body = {
        'destinationType': 'STORAGE_AREA',
        'storageAreaId': storageAreaId,
      };
    } else if (storageId != null || assetType == 'STORAGE_UNIT') {
      body = {'destinationType': 'STORAGE', 'storageLocationId': storageId};
    } else {
      // Translate the scanned process to the execution ID required by the API.
      // Eligibility, station and process state are validated by the backend.
      String? knownExecution;
      for (final process in processes ?? <ProcessExecution>[]) {
        if (process.processId == processId && processId != null) {
          knownExecution = process.id;
          break;
        }
      }
      final execution =
          executionId ??
          knownExecution ??
          (processId == null ? null : await _findExecution(visit, processId));
      body = {
        'destinationType': 'PROCESS_AREA',
        'processExecutionId': execution,
      };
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
    final execution = body['processExecutionId'];
    if (body['destinationType'] == 'PROCESS_AREA' &&
        execution is String &&
        (assetType == 'PROCESS' || assetType == 'MACHINE')) {
      return PlacementScan(
        visitId: lot.visitId,
        executionId: execution,
        assetType: assetType!,
        uid: uid,
      );
    }
    return null;
  }

  static String? _id(
    Map<String, Object?> row,
    String snakeCase,
    String camelCase,
  ) {
    for (final key in [snakeCase, camelCase]) {
      final value = jsonString(row, key)?.trim();
      if (value != null && value.isNotEmpty) return value;
    }
    return null;
  }

  Future<String?> _findExecution(String visit, String processId) async {
    var loaded = 0;
    for (var page = 0; ; page++) {
      final batch = Page.fromJson(
        await _client.get('station-visits/$visit/processes?page=$page&size=20'),
        (row) => row,
      );
      for (final row in batch.items) {
        if (_id(row, 'process_id', 'processId') == processId) {
          return _id(row, 'process_execution_id', 'processExecutionId') ??
              jsonId(row);
        }
      }
      loaded += batch.items.length;
      if (batch.items.isEmpty || loaded >= batch.total) {
        return null;
      }
    }
  }
}
