import '../domain/incoming_lot.dart';
import '../domain/placement_scan.dart';
import '../domain/process_execution.dart';
import '../domain/storage_unit.dart';
import '../../nfc/domain/nfc_service.dart';
import 'storage_units_repository.dart';
import '../../nfc/domain/nfc_tag.dart';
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
  StorageUnitsRepository get storageUnitsRepository =>
      StorageUnitsRepository(_client);

  Future<void> retrieve(String lotId, String locationId, String uid) async {
    final tag = await _resolve(uid);
    final result = await _client.request(
      'storage-locations/${Uri.encodeComponent(locationId)}/retrieve',
      method: 'POST',
      body: {'lotId': lotId, 'trolleyId': tag.trolleyId},
    );
    if (result['retrieved'] != true ||
        result['lotId'] != lotId ||
        result['trolleyId'] != tag.trolleyId) {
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
          final result = await _client.request(
            '$lotPath/trolley-link',
            method: 'POST',
            body: body,
          );
          if (result['trolley_id'] != body['trolleyId']) {
            throw const FormatException('Unconfirmed trolley link');
          }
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

  Future<NfcTag> _resolve(String uid) async => NfcTag.fromJson(
    await _client.request('nfc/resolve', method: 'POST', body: {'uid': uid}),
  );

  Future<PlacementScan?> receive(
    IncomingLot lot,
    String uid, {
    List<ProcessExecution>? processes,
    StorageUnitSelector? selectStorageUnit,
  }) async {
    final tag = await _resolve(uid);
    final visit = Uri.encodeComponent(lot.visitId);
    final Map<String, Object?> body;
    final processId = tag.processId;
    final assetType = tag.assetType;
    if (assetType == 'STORAGE_UNIT') {
      body = {
        'destinationType': 'STORAGE',
        'storageLocationId': tag.storageLocationId,
      };
    } else if (assetType == 'STORAGE_AREA') {
      if (selectStorageUnit == null) {
        throw const FormatException('Storage unit selection is required');
      }
      final unit = await selectStorageUnit(
        tag.storageAreaId!,
        tag.storageAreaCode,
      );
      if (unit == null) throw const ScanCancelled();
      if (unit.areaId != tag.storageAreaId || !unit.active) {
        throw const FormatException('Invalid selected storage unit');
      }
      body = {'destinationType': 'STORAGE', 'storageLocationId': unit.id};
    } else if (assetType == 'PROCESS' || assetType == 'MACHINE') {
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
          knownExecution ??
          (processId == null ? null : await _findExecution(visit, processId));
      body = {
        'destinationType': 'PROCESS_AREA',
        'processExecutionId': execution,
      };
    } else {
      throw FormatException('Unsupported placement asset type: $assetType');
    }
    final result = await _client.request(
      'station-visits/$visit/receive-and-place',
      method: 'POST',
      body: body,
    );
    if (result['lotId'] != lot.lotId ||
        result['destinationType'] != body['destinationType'] ||
        jsonDate(result, 'placedAt') == null) {
      throw const FormatException('Unconfirmed lot receipt');
    }
    final execution = body['processExecutionId'];
    if (body['destinationType'] == 'PROCESS_AREA' &&
        execution is String &&
        (assetType == 'PROCESS' || assetType == 'MACHINE')) {
      return PlacementScan(
        lotId: lot.lotId,
        visitId: lot.visitId,
        executionId: execution,
        assetType: assetType,
        uid: uid,
        machineName: tag.machineName,
      );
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
        if (jsonRequiredString(row, 'process_id') == processId) {
          return jsonId(row);
        }
      }
      loaded += batch.items.length;
      if (batch.items.isEmpty || loaded >= batch.total) {
        return null;
      }
    }
  }
}
