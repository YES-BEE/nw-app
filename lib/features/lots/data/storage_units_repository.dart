import '../../../core/data/page.dart';
import '../../../core/network/authenticated_api_client.dart';
import '../domain/storage_unit.dart';

class StorageUnitsRepository {
  const StorageUnitsRepository(this._client);
  final AuthenticatedApiClient _client;

  Future<Page<StorageUnit>> fetchPage({
    required String areaId,
    required int page,
    required int size,
  }) async {
    final batch = Page.fromJson(
      await _client.get(
        'storage-areas/${Uri.encodeComponent(areaId)}/units?page=$page&size=$size',
      ),
      StorageUnit.fromJson,
    );
    if (batch.items.any((unit) => unit.areaId != areaId)) {
      throw const FormatException(
        'Storage unit does not belong to the requested area',
      );
    }
    return Page(
      items: batch.items.where((unit) => unit.active).toList(growable: false),
      sourceCount: batch.items.length,
      total: batch.total,
    );
  }
}
