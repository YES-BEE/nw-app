import '../../../core/data/json_fields.dart';

class NfcTag {
  const NfcTag({
    required this.uid,
    required this.assetType,
    this.trolleyId,
    this.processId,
    this.storageLocationId,
    this.storageAreaId,
    this.storageAreaCode,
    this.machineId,
    this.machineName,
  });
  final String uid;
  final String assetType;
  final String? trolleyId;
  final String? processId;
  final String? storageLocationId;
  final String? storageAreaId;
  final String? storageAreaCode;
  final String? machineId;
  final String? machineName;
  bool get isTrolley => assetType == 'TROLLEY' && trolleyId != null;

  bool matches(String scannedUid) {
    String normalize(String value) =>
        value.replaceAll(RegExp(r'[\s:-]'), '').toUpperCase();
    return normalize(uid) == normalize(scannedUid);
  }

  factory NfcTag.fromJson(Map<String, Object?> json) {
    final type = jsonRequiredString(json, 'asset_type');
    final reference = switch (type) {
      'TROLLEY' => 'trolley_id',
      'PROCESS' || 'MACHINE' => 'process_id',
      'STORAGE_UNIT' => 'storage_location_id',
      'STORAGE_AREA' => 'storage_area_id',
      'STATION' => 'station_id',
      _ => throw const FormatException('Invalid asset_type'),
    };
    jsonRequiredString(json, reference);
    return NfcTag(
      uid: jsonRequiredString(json, 'uid'),
      assetType: type,
      trolleyId: jsonString(json, 'trolley_id'),
      processId: jsonString(json, 'process_id'),
      storageLocationId: jsonString(json, 'storage_location_id'),
      storageAreaId: jsonString(json, 'storage_area_id'),
      storageAreaCode: jsonString(json, 'storage_area_code'),
      machineId: jsonString(json, 'machine_id'),
      machineName: jsonString(json, 'machine_name'),
    );
  }
}
