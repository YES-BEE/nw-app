import '../../../core/data/json_fields.dart';

/// Process and route information captured when the lot was dispatched.
class NotificationProcess {
  const NotificationProcess({
    this.executionId,
    this.id,
    this.name,
    this.code,
    this.status,
  });
  final String? executionId;
  final String? id;
  final String? name;
  final String? code;
  final String? status;

  factory NotificationProcess.fromJson(
    Map<String, Object?> json,
    String prefix,
  ) => NotificationProcess(
    executionId: jsonString(json, '${prefix}ProcessExecutionId'),
    id: jsonString(json, '${prefix}ProcessId'),
    name: jsonString(json, '${prefix}ProcessName'),
    code: jsonString(json, '${prefix}ProcessCode'),
    status: jsonString(json, '${prefix}ProcessStatus'),
  );
}

class NotificationStep {
  const NotificationStep({
    this.id,
    this.sequence,
    this.status,
    this.stationId,
    this.stationCode,
    this.stationName,
  });
  final String? id;
  final int? sequence;
  final String? status;
  final String? stationId;
  final String? stationCode;
  final String? stationName;

  factory NotificationStep.fromJson(Map<String, Object?> json, String prefix) =>
      NotificationStep(
        id: jsonString(json, '${prefix}StepId'),
        sequence: jsonInt(json, '${prefix}StepSequence'),
        status: jsonString(json, '${prefix}StepStatus'),
        stationId: jsonString(json, '${prefix}StepStationId'),
        stationCode: jsonString(json, '${prefix}StepStationCode'),
        stationName: jsonString(json, '${prefix}StepStationName'),
      );
}
