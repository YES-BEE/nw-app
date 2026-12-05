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
    this.code,
    this.sequence,
    this.startedAt,
    this.completedAt,
    this.version,
  });
  final String id;
  final String name;
  final String status;
  final String nfcMode;
  final bool quality;
  final String? processId;
  final String? reason;
  final String? code;
  final int? sequence;
  final DateTime? startedAt;
  final DateTime? completedAt;
  final int? version;
  bool get superseded =>
      status == 'SKIPPED' &&
      (reason?.startsWith('Superseded by Manager route revision:') ?? false);
  bool get finished => status == 'COMPLETED' || status == 'SKIPPED';
  factory ProcessExecution.fromJson(Map<String, Object?> row) =>
      ProcessExecution(
        id: jsonId(row),
        processId: jsonRequiredString(row, 'process_id'),
        reason: jsonString(row, 'reason'),
        code: jsonString(row, 'code'),
        sequence: jsonInt(row, 'sequence_no'),
        startedAt: jsonDate(row, 'started_at'),
        completedAt: jsonDate(row, 'completed_at'),
        version: jsonInt(row, 'version'),
        name: jsonRequiredString(row, 'name'),
        status: jsonRequiredString(row, 'status'),
        nfcMode: jsonRequiredString(row, 'nfc_mode'),
        quality: jsonBool(row, 'quality'),
      );
}
