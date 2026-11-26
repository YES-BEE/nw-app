import '../../../core/data/json_fields.dart';

class ProcessExecution {
  const ProcessExecution({
    required this.id,
    required this.name,
    required this.status,
    required this.nfcMode,
    required this.quality,
    this.processId,
    this.reason,
  });
  final String id;
  final String name;
  final String status;
  final String nfcMode;
  final bool quality;
  final String? processId;
  final String? reason;
  bool get superseded =>
      status == 'SKIPPED' &&
      (reason?.startsWith('Superseded by Manager route revision:') ?? false);
  bool get finished => status == 'COMPLETED' || status == 'SKIPPED';
  factory ProcessExecution.fromJson(Map<String, Object?> row) =>
      ProcessExecution(
        id: jsonId(row),
        processId: jsonString(row, 'process_id'),
        reason: jsonString(row, 'reason'),
        name: jsonString(row, 'name') ?? jsonString(row, 'code') ?? '',
        status: jsonString(row, 'status') ?? '',
        nfcMode: jsonString(row, 'nfc_mode') ?? 'PROCESS',
        quality: row['quality'] == true,
      );
}
