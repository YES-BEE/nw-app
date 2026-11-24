import '../../../core/network/api_failure.dart';

typedef LocationReader = Future<Map<String, Object?>> Function(String path);

/// Resolves display names using existing asset reads, never IDs as UI labels.
class LotLocationResolver {
  LotLocationResolver(this._read);
  final LocationReader _read;
  final _names = <String, Future<String?>>{};
  String? _text(Map<String, Object?> row, List<String> keys) {
    for (final key in keys) {
      final value = row[key];
      if (value is String && value.trim().isNotEmpty) return value.trim();
    }
    return null;
  }

  Future<String?> resolve(Map<String, Object?> row) async {
    final explicit = _text(row, [
      'current_location_name',
      'currentLocationName',
      'location_label',
    ]);
    if (explicit != null) return explicit;
    final type = row['current_location_type'];
    final inline = _text(row, switch (type) {
      'TROLLEY' => ['trolley_code', 'trolley_name'],
      'PROCESS_AREA' => ['current_process', 'process_name', 'station_name'],
      _ => ['storage_location_name', 'storage_area_name'],
    });
    if (inline != null) return inline;
    final id = _text(row, ['current_location_id']);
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
      try {
        return _text(await _read(path), ['name', 'code']);
      } on ApiFailure catch (error) {
        if (error.kind == ApiFailureKind.sessionExpired) rethrow;
        // Optional display metadata may be unavailable under the role's scope.
        return null;
      } on Exception {
        return null;
      }
    });
  }
}
