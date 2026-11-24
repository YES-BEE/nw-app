import '../../../core/data/json_fields.dart';

class ProcessExecution {
  const ProcessExecution({
    required this.id,
    required this.name,
    required this.status,
    required this.nfcMode,
    required this.quality,
  });
  final String id;
  final String name;
  final String status;
  final String nfcMode;
  final bool quality;
  factory ProcessExecution.fromJson(Map<String, Object?> row) =>
      ProcessExecution(
        id: jsonId(row),
        name: jsonString(row, 'name') ?? jsonString(row, 'code') ?? '',
        status: jsonString(row, 'status') ?? '',
        nfcMode: jsonString(row, 'nfc_mode') ?? 'PROCESS',
        quality: row['quality'] == true,
      );
}
