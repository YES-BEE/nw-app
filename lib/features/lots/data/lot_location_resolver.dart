import '../../../core/data/json_fields.dart';

typedef LocationReader = Future<Map<String, Object?>> Function(String path);

/// Resolves display names using existing asset reads, never IDs as UI labels.
class LotLocationResolver {
  LotLocationResolver(this._read);
  final LocationReader _read;
  final _names = <String, Future<String?>>{};
  Future<String?> resolve(Map<String, Object?> row) async {
    final type = jsonString(row, 'current_location_type');
    if (type == null) return null;
    final inline = type == 'TROLLEY' ? jsonString(row, 'trolley_code') : null;
    if (inline != null) return inline;
    final id = jsonString(row, 'current_location_id');
    final resource = switch (type) {
      'TROLLEY' => 'trolleys',
      'PROCESS_AREA' => 'stations',
      'STORAGE' => 'storage-locations',
      'STORAGE_AREA' => 'storage-areas',
      _ => null,
    };
    if (id == null || resource == null) return null;
    final path = '$resource/${Uri.encodeComponent(id)}';
    return _names.putIfAbsent(path, () async {
      final asset = await _read(path);
      return jsonRequiredString(asset, type == 'TROLLEY' ? 'code' : 'name');
    });
  }
}
