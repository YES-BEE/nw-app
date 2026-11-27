import '../../../core/data/json_fields.dart';

class StorageUnit {
  const StorageUnit({
    required this.id,
    required this.areaId,
    required this.stationId,
    required this.code,
    required this.name,
    required this.active,
    required this.version,
  });

  final String id;
  final String areaId;
  final String stationId;
  final String code;
  final String name;
  final bool active;
  final int version;

  factory StorageUnit.fromJson(Map<String, Object?> json) => StorageUnit(
    id: jsonId(json),
    areaId: jsonRequiredString(json, 'storage_area_id'),
    stationId: jsonRequiredString(json, 'station_id'),
    code: jsonRequiredString(json, 'code'),
    name: jsonRequiredString(json, 'name'),
    active: jsonBool(json, 'active'),
    version: jsonRequiredInt(json, 'version'),
  );
}

typedef StorageUnitSelector =
    Future<StorageUnit?> Function(String areaId, String? areaCode);
