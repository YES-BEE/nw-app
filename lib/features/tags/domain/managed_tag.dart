class ManagedTag {
  const ManagedTag({
    required this.id,
    required this.name,
    required this.uid,
    required this.status,
    required this.assigned,
    required this.references,
    this.assetType,
  });

  final String id;
  final String name;
  final String uid;
  final String status;
  final bool assigned;
  final String? assetType;
  final Map<String, String> references;

  factory ManagedTag.fromJson(Map<String, Object?> json) {
    String requiredText(String key) {
      final value = json[key];
      if (value is! String || value.trim().isEmpty) {
        throw FormatException('Invalid tag $key');
      }
      return value;
    }

    final status = requiredText('status');
    if (!{'ACTIVE', 'DELETED'}.contains(status) || json['assigned'] is! bool) {
      throw const FormatException('Invalid tag state');
    }
    final references = <String, String>{};
    for (final key in [
      'trolley_id',
      'station_id',
      'process_id',
      'machine_id',
      'storage_area_id',
      'storage_location_id',
    ]) {
      if (json[key] != null) references[key] = requiredText(key);
    }
    return ManagedTag(
      id: requiredText('id'),
      name: requiredText('name'),
      uid: requiredText('uid'),
      status: status,
      assigned: json['assigned'] as bool,
      assetType: json['asset_type'] == null ? null : requiredText('asset_type'),
      references: Map.unmodifiable(references),
    );
  }
}
