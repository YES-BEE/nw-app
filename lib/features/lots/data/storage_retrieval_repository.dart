import '../../../core/data/json_fields.dart';
import '../../../core/data/page.dart';
import '../../../core/network/api_failure.dart';
import '../../../core/network/authenticated_api_client.dart';
import '../domain/storage_failure.dart';

typedef StoredLot = ({
  String unitId,
  String unitCode,
  String lotId,
  String lotNumber,
});

class StorageRetrievalRepository {
  const StorageRetrievalRepository(this._client);

  final AuthenticatedApiClient _client;

  Future<Map<String, Object?>> _resolve(String uid) =>
      _client.request('nfc/resolve', method: 'POST', body: {'uid': uid});

  Future<StoredLot> findStoredLot(String uid) async {
    final tag = await _resolve(uid);
    if (tag['asset_type'] != 'STORAGE_UNIT') throw StorageFailure.wrongUnit;
    final unitId = _required(tag, 'storage_location_id');
    final unitCode = _required(tag, 'storage_unit_code');
    if (tag['storage_unit_active'] != true) {
      throw const ApiFailure(
        ApiFailureKind.request,
        code: 'STORAGE_UNIT_INACTIVE',
      );
    }
    if (tag['occupied'] == false) throw StorageFailure.emptyUnit;
    if (tag['occupied'] != true) {
      throw const FormatException('Missing unit availability');
    }
    final page = Page.fromJson(
      await _client.get(
        'storage-units/${Uri.encodeComponent(unitId)}/occupancies?page=0&size=1',
      ),
      (row) => row,
    );
    if (page.items.isEmpty) {
      // Occupancy details are filtered by lot authorization. Availability must
      // never be used to infer or bypass access to a hidden lot.
      throw const ApiFailure(ApiFailureKind.access);
    }
    if (page.total != 1 || page.items.length != 1) {
      throw const FormatException('Invalid Storage Unit occupancy');
    }
    final occupancy = page.items.single;
    return (
      unitId: unitId,
      unitCode: unitCode,
      lotId: _required(occupancy, 'lot_id'),
      lotNumber: _required(occupancy, 'lot_number'),
    );
  }

  Future<void> retrieve(StoredLot lot, String trolleyUid) async {
    final tag = await _resolve(trolleyUid);
    if (tag['asset_type'] != 'TROLLEY') throw StorageFailure.wrongTrolley;
    final trolleyId = _required(tag, 'trolley_id');
    if (tag['lot_id'] != null) throw StorageFailure.occupiedTrolley;
    final result = await _client.request(
      'storage-units/${Uri.encodeComponent(lot.unitId)}/retrieve',
      method: 'POST',
      body: {'lotId': lot.lotId, 'trolleyId': trolleyId},
    );
    if (result['retrieved'] != true ||
        result['lotId'] != lot.lotId ||
        result['trolleyId'] != trolleyId) {
      throw const FormatException('Unconfirmed storage retrieval');
    }
  }

  static String _required(Map<String, Object?> json, String key) {
    final value = jsonString(json, key)?.trim();
    if (value == null || value.isEmpty) throw FormatException('Missing $key');
    return value;
  }
}
